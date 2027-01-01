// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

struct ScreenshotAnnotationStrings {
    let unavailable: String
    let warning: String
    let repair: String
    let review: String
    let reviewBanner: String
    let compare: String

    static func undo(_ language: AppLanguage) -> String {
        switch language {
        case .zhHans: return "撤销"
        case .zhTW, .zhHK: return "還原"
        case .ja: return "取り消す"
        case .ko: return "실행 취소"
        case .de: return "Widerrufen"
        case .fr: return "Annuler"
        case .es: return "Deshacer"
        case .it: return "Annulla"
        case .ptBR: return "Desfazer"
        case .ru: return "Отменить"
        case .uk: return "Скасувати"
        case .tr: return "Geri al"
        case .nl: return "Herstel"
        case .cs: return "Zpět"
        case .sk: return "Späť"
        case .ca: return "Desfés"
        case .enUS: return "Undo"
        }
    }

    static func redo(_ language: AppLanguage) -> String {
        switch language {
        case .zhHans: return "重做"
        case .zhTW, .zhHK: return "重做"
        case .ja: return "やり直す"
        case .ko: return "다시 실행"
        case .de: return "Wiederholen"
        case .fr: return "Rétablir"
        case .es: return "Rehacer"
        case .it: return "Ripristina"
        case .ptBR: return "Refazer"
        case .ru: return "Повторить"
        case .uk: return "Повторити"
        case .tr: return "Yinele"
        case .nl: return "Opnieuw"
        case .cs: return "Znovu"
        case .sk: return "Znova"
        case .ca: return "Refés"
        case .enUS: return "Redo"
        }
    }

    static var current: Self {
        switch L10n.shared.language {
        case .enUS: return Self(unavailable: "Source unavailable. Choose a new image.", warning: "Blur and mosaic may leave details readable. Use a solid cover for secrets. Earlier clipboard and history copies remain unchanged.", repair: "Repair background", review: "Confirm cover", reviewBanner: "Background updated. Confirm each cover still hides sensitive content before exporting.", compare: "Compare with previous image")
        case .nl: return Self(unavailable: "Bron niet beschikbaar. Kies een nieuwe afbeelding.", warning: "Vervaging en mozaïek kunnen leesbaar blijven. Gebruik een dichte dekking voor geheimen. Eerdere kopieën in klembord en geschiedenis blijven ongewijzigd.", repair: "Achtergrond herstellen", review: "Dekking bevestigen", reviewBanner: "Achtergrond bijgewerkt. Controleer of elke dekking gevoelige inhoud nog steeds verbergt voordat je exporteert.", compare: "Vergelijk met vorige afbeelding")
        case .cs: return Self(unavailable: "Zdroj není dostupný. Vyberte nový obrázek.", warning: "Rozmazání a mozaika mohou zůstat čitelné. Citlivé údaje zakryjte plnou barvou. Starší kopie ve schránce a historii se nemění.", repair: "Opravit pozadí", review: "Potvrdit zakrytí", reviewBanner: "Pozadí bylo aktualizováno. Před exportem zkontrolujte, že každé zakrytí stále skrývá citlivý obsah.", compare: "Porovnat s předchozím obrázkem")
        case .ca: return Self(unavailable: "Origen no disponible. Tria una imatge nova.", warning: "El desenfocament i el mosaic poden continuar sent llegibles. Tapa les dades sensibles amb un color sòlid. Les còpies anteriors del porta-retalls i de l’historial no canvien.", repair: "Repara el fons", review: "Confirma la cobertura", reviewBanner: "S’ha actualitzat el fons. Confirma que cada cobertura continua ocultant el contingut sensible abans d’exportar.", compare: "Compara amb la imatge anterior")
        case .zhHans: return Self(unavailable: "来源不可用，请重新选择图片。", warning: "模糊和马赛克仍可能被辨认，敏感信息请用实色遮挡。历史与剪贴板中的旧副本不会改变。", repair: "背景修补", review: "确认此处遮挡", reviewBanner: "底图已更新，导出前请确认每处遮挡仍盖住敏感内容。", compare: "对比更新前的底图")
        case .zhTW, .zhHK: return Self(unavailable: "來源不可用，請重新選取圖片。", warning: "模糊和馬賽克仍可能被辨認，敏感資訊請用實色遮擋。歷史和剪貼簿中的舊副本不會改變。", repair: "背景修補", review: "確認此處遮擋", reviewBanner: "底圖已更新，匯出前請確認每處遮擋仍蓋住敏感內容。", compare: "對比更新前的底圖")
        case .ja: return Self(unavailable: "元の画像がありません。画像を選んでください。", warning: "ぼかしやモザイクでも読める場合があります。機密情報は塗りつぶしてください。履歴とクリップボードの古いコピーは変わりません。", repair: "背景を修復", review: "このマスクを確認", reviewBanner: "背景が更新されました。書き出す前に各マスクが機密情報を隠しているか確認してください。", compare: "更新前の画像と比較")
        case .ko: return Self(unavailable: "원본을 사용할 수 없습니다. 이미지를 선택하세요.", warning: "흐림과 모자이크로도 내용이 보일 수 있습니다. 기밀 정보는 단색으로 가리세요. 기록과 클립보드의 기존 사본은 유지됩니다.", repair: "배경 복구", review: "가림 확인", reviewBanner: "배경이 업데이트되었습니다. 내보내기 전에 각 가림이 민감한 내용을 가리고 있는지 확인하세요.", compare: "이전 이미지와 비교")
        case .fr: return Self(unavailable: "Source indisponible. Choisissez une image.", warning: "Le flou et la mosaïque peuvent rester lisibles. Masquez les secrets par un aplat. Les anciennes copies du presse-papiers et de l’historique restent intactes.", repair: "Réparer le fond", review: "Confirmer le masque", reviewBanner: "Arrière-plan mis à jour. Vérifiez que chaque masque couvre encore le contenu sensible avant d’exporter.", compare: "Comparer avec l’image précédente")
        case .de: return Self(unavailable: "Quelle fehlt. Bild auswählen.", warning: "Unschärfe und Mosaik können lesbar bleiben. Vertrauliches deckend übermalen. Alte Kopien in Verlauf und Zwischenablage bleiben erhalten.", repair: "Hintergrund reparieren", review: "Maske bestätigen", reviewBanner: "Hintergrund aktualisiert. Prüfen Sie vor dem Export, ob jede Maske sensible Inhalte weiter abdeckt.", compare: "Mit vorherigem Bild vergleichen")
        case .es: return Self(unavailable: "Origen no disponible. Elige una imagen.", warning: "El desenfoque y el mosaico pueden ser legibles. Tapa los secretos con color sólido. Las copias anteriores del historial y portapapeles no cambian.", repair: "Reparar fondo", review: "Confirmar máscara", reviewBanner: "Fondo actualizado. Confirma que cada máscara sigue cubriendo el contenido sensible antes de exportar.", compare: "Comparar con la imagen anterior")
        case .it: return Self(unavailable: "Origine non disponibile. Scegli un’immagine.", warning: "Sfocatura e mosaico possono restare leggibili. Copri i segreti con un colore pieno. Le vecchie copie negli appunti e nella cronologia restano invariate.", repair: "Ripara sfondo", review: "Conferma maschera", reviewBanner: "Sfondo aggiornato. Conferma che ogni maschera copra ancora i contenuti sensibili prima di esportare.", compare: "Confronta con l’immagine precedente")
        case .ptBR: return Self(unavailable: "Origem indisponível. Escolha uma imagem.", warning: "O desfoque e o mosaico podem ser legíveis. Cubra segredos com cor sólida. Cópias anteriores no histórico e na área de transferência não mudam.", repair: "Reparar fundo", review: "Confirmar máscara", reviewBanner: "Fundo atualizado. Confirme se cada máscara ainda cobre o conteúdo sensível antes de exportar.", compare: "Comparar com a imagem anterior")
        case .tr: return Self(unavailable: "Kaynak yok. Bir resim seçin.", warning: "Bulanıklık ve mozaik okunabilir kalabilir. Gizli bilgileri düz renkle kapatın. Geçmişteki ve panodaki eski kopyalar değişmez.", repair: "Arka planı onar", review: "Maskeyi onayla", reviewBanner: "Arka plan güncellendi. Dışa aktarmadan önce her maskenin hassas içeriği hâlâ örttüğünü doğrulayın.", compare: "Önceki görüntüyle karşılaştır")
        case .ru: return Self(unavailable: "Источник недоступен. Выберите изображение.", warning: "Размытие и мозаика могут быть читаемы. Закрасьте секретные данные сплошным цветом. Старые копии в истории и буфере не изменятся.", repair: "Восстановить фон", review: "Подтвердить маску", reviewBanner: "Фон обновлён. Перед экспортом убедитесь, что каждая маска по-прежнему скрывает конфиденциальные данные.", compare: "Сравнить с прежним изображением")
        case .uk: return Self(unavailable: "Джерело недоступне. Виберіть зображення.", warning: "Розмиття й мозаїка можуть залишатися читабельними. Закрийте таємні дані суцільним кольором. Старі копії в історії та буфері не зміняться.", repair: "Відновити тло", review: "Підтвердити маску", reviewBanner: "Тло оновлено. Перед експортом переконайтеся, що кожна маска досі приховує чутливі дані.", compare: "Порівняти з попереднім зображенням")
        case .sk: return Self(unavailable: "Zdroj nie je dostupný. Vyberte obrázok.", warning: "Rozmazanie a mozaika môžu zostať čitateľné. Tajné údaje prekryte plnou farbou. Staré kópie v histórii a schránke sa nezmenia.", repair: "Opraviť pozadie", review: "Potvrdiť masku", reviewBanner: "Pozadie bolo aktualizované. Pred exportom skontrolujte, že každá maska stále zakrýva citlivý obsah.", compare: "Porovnať s predchádzajúcim obrázkom")
        }
    }
}

struct ScreenshotBrushStrings {
    let styles, palette, nib, new, load, export, invalid, wheel: String

    static var current: Self {
        switch L10n.shared.language {
        case .enUS:
            return Self(styles: "Styles", palette: "Palette", nib: "Nib", new: "New", load: "Import", export: "Export", invalid: "Invalid palette or file error", wheel: "Scroll over a color for opacity or over width for nibs")
        case .nl:
            return Self(styles: "Stijlen", palette: "Palet", nib: "Punt", new: "Nieuw", load: "Importeren", export: "Exporteren", invalid: "Ongeldig palet of bestandsfout", wheel: "Scrol over een kleur voor dekking of over breedte voor punten")
        case .cs:
            return Self(styles: "Styly", palette: "Paleta", nib: "Hrot", new: "Nový", load: "Importovat", export: "Exportovat", invalid: "Neplatná paleta nebo chyba souboru", wheel: "Posouváním nad barvou měníte průhlednost, nad šířkou hrot")
        case .ca:
            return Self(styles: "Estils", palette: "Paleta", nib: "Punta", new: "Nova", load: "Importa", export: "Exporta", invalid: "Paleta no vàlida o error de fitxer", wheel: "Desplaça sobre un color per a l’opacitat o sobre el gruix per a la punta")
        case .zhHans:
            return Self(styles: "标注样式", palette: "调色板", nib: "笔尖", new: "新建", load: "导入", export: "导出", invalid: "色板无效或文件错误", wheel: "在色块上滚动调整透明度，在粗细上滚动切换笔尖")
        case .zhTW, .zhHK:
            return Self(styles: "標註樣式", palette: "調色盤", nib: "筆尖", new: "新增", load: "匯入", export: "匯出", invalid: "色盤無效或檔案錯誤", wheel: "在色塊上捲動調整透明度，在粗細上捲動切換筆尖")
        case .ja:
            return Self(styles: "スタイル", palette: "パレット", nib: "ペン先", new: "新規", load: "読み込む", export: "書き出す", invalid: "パレットが無効かファイルエラーです", wheel: "色の上でスクロールして不透明度、太さの上でペン先を変更")
        case .ko:
            return Self(styles: "스타일", palette: "팔레트", nib: "펜촉", new: "새로 만들기", load: "가져오기", export: "내보내기", invalid: "잘못된 팔레트 또는 파일 오류", wheel: "색상 위에서 스크롤하면 불투명도, 굵기 위에서는 펜촉 변경")
        case .fr:
            return Self(styles: "Styles", palette: "Palette", nib: "Pointe", new: "Créer", load: "Importer", export: "Exporter", invalid: "Palette invalide ou erreur de fichier", wheel: "Défilez sur la couleur pour l’opacité, sur la largeur pour la pointe")
        case .de:
            return Self(styles: "Stile", palette: "Palette", nib: "Spitze", new: "Neu", load: "Importieren", export: "Exportieren", invalid: "Ungültige Palette oder Dateifehler", wheel: "Scrollen über Farbe ändert Deckkraft, über Breite die Spitze")
        case .es:
            return Self(styles: "Estilos", palette: "Paleta", nib: "Punta", new: "Nueva", load: "Importar", export: "Exportar", invalid: "Paleta no válida o error de archivo", wheel: "Desplaza sobre el color para la opacidad y sobre el ancho para la punta")
        case .it:
            return Self(styles: "Stili", palette: "Tavolozza", nib: "Punta", new: "Nuova", load: "Importa", export: "Esporta", invalid: "Tavolozza non valida o errore file", wheel: "Scorri sul colore per l’opacità e sullo spessore per la punta")
        case .ptBR:
            return Self(styles: "Estilos", palette: "Paleta", nib: "Ponta", new: "Nova", load: "Importar", export: "Exportar", invalid: "Paleta inválida ou erro de arquivo", wheel: "Role sobre a cor para opacidade ou sobre a largura para a ponta")
        case .tr:
            return Self(styles: "Stiller", palette: "Palet", nib: "Uç", new: "Yeni", load: "İçe aktar", export: "Dışa aktar", invalid: "Geçersiz palet veya dosya hatası", wheel: "Opaklık için renk, uç için kalınlık üzerinde kaydırın")
        case .ru:
            return Self(styles: "Стили", palette: "Палитра", nib: "Перо", new: "Создать", load: "Импорт", export: "Экспорт", invalid: "Ошибка палитры или файла", wheel: "Прокрутка над цветом меняет непрозрачность, над толщиной — перо")
        case .uk:
            return Self(styles: "Стилі", palette: "Палітра", nib: "Перо", new: "Створити", load: "Імпорт", export: "Експорт", invalid: "Помилка палітри або файлу", wheel: "Прокрутка над кольором змінює непрозорість, над товщиною — перо")
        case .sk:
            return Self(styles: "Štýly", palette: "Paleta", nib: "Hrot", new: "Nová", load: "Importovať", export: "Exportovať", invalid: "Neplatná paleta alebo chyba súboru", wheel: "Posúvaním nad farbou zmeníte krytie, nad šírkou hrot")
        }
    }
}
