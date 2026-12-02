import Foundation

// MARK: - Perfil completo de Free Fire (respuesta de /api/ff/profile)

/// Imágenes del perfil expuestas por el servidor (rutas relativas del Estudio).
struct FFProfileImages: Decodable {
    let avatarImage: String?
    let bannerImage: String?
    let headPicImage: String?
    let gameBagImage: String?
    let titleImage: String?
    let badgeImage: String?
    let weaponSkinImages: [String]?
}

struct FFClanProfile: Decodable {
    let id: String?
    let name: String?
    let level: Int?
    let members: Int?
    let capacity: Int?
    let captainId: String?
    let captainNick: String?
    let captainLevel: Int?
}

struct FFPetProfile: Decodable {
    let id: String?
    let level: Int?
    let exp: Int?
    let skinId: Int?
    let skillId: Int?
}

struct FFSocialProfile: Decodable {
    let gender: String?
    let language: String?
    let active: String?
    let mode: String?
    let signature: String?
}

/// Perfil completo del jugador: identidad, rangos, social, clan, mascota y
/// cuenta. Los campos son opcionales para tolerar respuestas parciales.
struct FFProfile: Decodable {
    let ok: Bool
    let nickname: String
    let avatarId: String?
    let level: Int?
    let accountRegion: String?
    let region: String?
    let exp: Int?
    let rank: Int?
    let rankingPoints: Int?
    let maxRank: Int?
    let peakRankPos: Int?
    let csRank: Int?
    let csRankingPoints: Int?
    let csMaxRank: Int?
    let seasonId: Int?
    let liked: Int?
    let badgeCount: Int?
    let badgeId: Int?
    let elitePass: Bool?
    let primeLevel: Int?
    let title: Int?
    let bannerId: Int?
    let headPic: Int?
    let gameBag: Int?
    let weaponSkins: [Int]?
    let releaseVersion: String?
    let createdAt: Int?
    let lastLoginAt: Int?
    let skinColor: Int?
    let skills: [Int]?
    let awakened: Bool?
    let clan: FFClanProfile?
    let pet: FFPetProfile?
    let social: FFSocialProfile?
    let creditScore: Int?
    let diamondCost: Int?
    let images: FFProfileImages?
    let itemCount: Int?
}
