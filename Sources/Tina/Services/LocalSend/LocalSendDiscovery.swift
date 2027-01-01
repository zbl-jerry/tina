// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation
import Network

final class LocalSendDiscovery {
    private static let limit = 16 * 1024
    private static let group = in_addr(s_addr: inet_addr("224.0.0.167"))
    private let queue: DispatchQueue
    private let loopbackPort: UInt16?
    private let received: (String, LocalSendDeviceInfo) -> Void
    private let failure: () -> Void
    private let recovered: (() -> Void)?
    private var monitor: NWPathMonitor?
    private var source: DispatchSourceRead?
    private var groupBound = false
    private var interfaces: [in_addr] = []
    private var local: LocalSendDeviceInfo?
    private(set) var interfaceCount = 0
    private(set) var multicastFailed = false
    var activeInterfaceIPs: [String] {
        guard loopbackPort == nil else { return [] }
        return LocalSendSupport.activeIPv4Addresses()
    }
    // One extra byte distinguishes a truncated datagram from a valid maximum-size packet.
    private var buffer = [UInt8](repeating: 0, count: LocalSendDiscovery.limit + 1)

    init(queue: DispatchQueue, loopbackPort: UInt16? = nil, received: @escaping (String, LocalSendDeviceInfo) -> Void,
         failure: @escaping () -> Void, recovered: (() -> Void)? = nil) {
        self.loopbackPort = loopbackPort
        self.queue = queue
        self.received = received
        self.failure = failure
        self.recovered = recovered
    }

    func start(_ info: LocalSendDeviceInfo) {
        stop()
        local = info
        if loopbackPort != nil { rebuild(); return }
        let monitor = NWPathMonitor()
        self.monitor = monitor
        // The initial path update also performs the first bind and announcement.
        monitor.pathUpdateHandler = { [weak self, weak monitor] _ in
            guard let self, let monitor, self.monitor === monitor else { return }
            self.rebuild()
        }
        monitor.start(queue: queue)
    }

    func stop() {
        monitor?.cancel()
        monitor = nil
        source?.cancel()
        source = nil
        interfaces.removeAll()
        local = nil
        interfaceCount = 0
        multicastFailed = false
    }

    private func address(_ ip: in_addr) -> sockaddr_in {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = (loopbackPort ?? 53317).bigEndian
        address.sin_addr = ip
        return address
    }

    private static func activeInterfaces() -> [in_addr] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let head else { return [] }
        defer { freeifaddrs(head) }
        var result: [in_addr] = []
        let required = UInt32(IFF_UP | IFF_RUNNING | IFF_MULTICAST)
        for node in sequence(first: head, next: { $0.pointee.ifa_next }) {
            let item = node.pointee
            guard item.ifa_flags & required == required,
                  item.ifa_flags & UInt32(IFF_LOOPBACK | IFF_POINTOPOINT) == 0,
                  let address = item.ifa_addr, address.pointee.sa_family == AF_INET else { continue }
            result.append(address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr })
        }
        return result
    }

    private func bindSocket(_ fd: Int32, to ip: in_addr) -> Bool {
        var address = self.address(ip)
        let size = socklen_t(address.sin_len)
        return withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, size) == 0 }
        }
    }

    private func failed() {
        multicastFailed = true
        AppLog.warning(.localSend, "discovery multicast_failed interfaces=\(interfaceCount) joined=\(interfaces.count)",
                       rateLimitKey: "multicast", interval: 10)
        failure()
    }

    func refresh(_ info: LocalSendDeviceInfo) {
        guard local != nil else { return }
        local = info
        if source == nil || interfaces.isEmpty || multicastFailed { rebuild() }
        else { announce(info) }
    }

    private func rebuild() {
        interfaces.removeAll()
        interfaceCount = 0
        multicastFailed = false
        source?.cancel()
        source = nil
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { failed(); return }
        var one: Int32 = 1
        guard fcntl(fd, F_SETFL, O_NONBLOCK) == 0,
              fcntl(fd, F_SETFD, FD_CLOEXEC) == 0,
              setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, 4) == 0,
              setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, 4) == 0 else {
            close(fd)
            failed()
            return
        }
        groupBound = !bindSocket(fd, to: in_addr())
        guard !groupBound || (errno == EADDRINUSE && bindSocket(fd, to: Self.group)) else {
            close(fd)
            failed()
            return
        }
        let candidates = loopbackPort == nil ? Self.activeInterfaces() : [in_addr(s_addr: inet_addr("127.0.0.1"))]
        interfaceCount = candidates.count
        interfaces = candidates.filter { ip in
            var membership = ip_mreq(imr_multiaddr: Self.group, imr_interface: ip)
            return setsockopt(fd, IPPROTO_IP, IP_ADD_MEMBERSHIP, &membership,
                              socklen_t(MemoryLayout<ip_mreq>.size)) == 0
        }
        let reader = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        reader.setCancelHandler { close(fd) }
        reader.setEventHandler { [weak self] in self?.read(fd) }
        source = reader
        reader.resume()
        if candidates.isEmpty {
            // No active LAN IPv4 interface (e.g., Wi-Fi off); not a permission denial.
            recovered?()
        } else if interfaces.isEmpty {
            failed()
        } else if let local {
            announce(local)
        }
    }

    func announce(_ info: LocalSendDeviceInfo) {
        // A legacy peer may cache the last address for our IP regardless of discoveryOnly.
        guard local != nil, info.discoveryOnly != true else { return }
        var info = info
        if info.announce == nil { info.announce = true }
        if info.announce == true { local = info }
        guard info.port != 0, let source, !interfaces.isEmpty,
              let data = try? JSONEncoder().encode(info), data.count <= Self.limit else { return }
        // Darwin can receive on a multicast-only bind, but sendto from that
        // address fails with EADDRNOTAVAIL. Keep the receiver and send from an
        // ephemeral port in that case. Peers use the TCP port in the announcement.
        let fd = groupBound ? socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP) : Int32(source.handle)
        guard fd >= 0 else { failed(); return }
        defer { if groupBound { close(fd) } }
        var ttl: UInt8 = loopbackPort == nil ? 1 : 0
        var loop: UInt8 = 1
        guard fcntl(fd, F_SETFL, O_NONBLOCK) == 0, fcntl(fd, F_SETFD, FD_CLOEXEC) == 0,
              setsockopt(fd, IPPROTO_IP, IP_MULTICAST_TTL, &ttl, 1) == 0,
              setsockopt(fd, IPPROTO_IP, IP_MULTICAST_LOOP, &loop, 1) == 0 else { failed(); return }
        var target = address(Self.group)
        let size = socklen_t(target.sin_len)
        var sent = false
        for var ip in interfaces {
            guard setsockopt(fd, IPPROTO_IP, IP_MULTICAST_IF, &ip, 4) == 0 else { continue }
            let count = withUnsafePointer(to: &target) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                    data.withUnsafeBytes { sendto(fd, $0.baseAddress, $0.count, 0, address, size) }
                }
            }
            if count == data.count { sent = true }
        }
        if sent {
            multicastFailed = false
            recovered?()
        } else { failed() }
    }

    private func read(_ fd: Int32) {
        let decoder = JSONDecoder()
        for _ in 0..<32 {
            guard source?.handle == UInt(fd), let local else { return }
            var sender = sockaddr_in()
            var length = socklen_t(MemoryLayout<sockaddr_in>.size)
            let count = withUnsafeMutablePointer(to: &sender) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                    recvfrom(fd, &buffer, Self.limit + 1, 0, address, &length)
                }
            }
            if count < 0 {
                if errno != EAGAIN && errno != EINTR { failed() }
                return
            }
            guard count > 0, count <= Self.limit else { continue }
            var host = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            guard inet_ntop(AF_INET, &sender.sin_addr, &host, socklen_t(INET_ADDRSTRLEN)) != nil else { continue }
            let ip = String(cString: host)
            let data = Data(buffer.prefix(count))
            guard LocalSendSupport.isLocalIP(ip),
                  let peer = try? decoder.decode(LocalSendDeviceInfo.self, from: data), peer.valid,
                  peer.protocol != local.protocol || peer.protocol.identifier(peer.fingerprint) != local.fingerprint else { continue }
            received(ip, peer)
        }
    }
}
