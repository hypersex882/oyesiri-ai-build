import SwiftUI

/// Enrutador de hojas: una vista por cada `AppSheet`.
struct SheetHost: View {
    let sheet: AppSheet

    var body: some View {
        content
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
    }

    private var detents: Set<PresentationDetent> {
        switch sheet {
        case .wallpaperDetail(_), .patchDetail(_):
            return [.large]
        case .risk(_):
            return [.medium]
        default:
            return [.medium, .large]
        }
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .logs:
            LogsSheet()
        case .search:
            SearchSheet()
        case .backup:
            BackupSheet()
        case .gestalt:
            GestaltSheet()
        case .update:
            UpdateSheet()
        case .diagnostics:
            DiagnosticsSheet()
        case .about:
            AboutSheet()
        case .license:
            LicenseSheet()
        case .buy:
            BuySheet()
        case .risk(let request):
            RiskSheet(request: request)
        case .patchDetail(let id):
            PatchDetailSheet(patchID: id)
        case .wallpaperDetail(let id):
            WallpaperDetailSheet(wallpaperID: id)
        case .fileActions(let file):
            FileActionsSheet(file: file)
        }
    }
}
