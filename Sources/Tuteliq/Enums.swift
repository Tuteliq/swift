import Foundation

/// Severity levels for detected content.
public enum Severity: String, Codable, Sendable {
    case low
    case medium
    case high
    case critical
}

/// Grooming risk levels.
public enum GroomingRisk: String, Codable, Sendable {
    case none
    case low
    case medium
    case high
    case critical
}

/// Overall risk levels.
public enum RiskLevel: String, Codable, Sendable {
    case safe
    case low
    case medium
    case high
    case critical
}

/// Emotion trend direction.
public enum EmotionTrend: String, Codable, Sendable {
    case improving
    case stable
    case worsening
}

/// Target audience for action plans.
///
/// Maps to the API `role` field on `POST /api/v1/guidance/action-plan`.
public enum Audience: String, Codable, Sendable {
    case child
    case parent
    case platform
}

/// Message role in grooming detection conversations.
public enum MessageRole: String, Codable, Sendable {
    case adult
    case child
    case unknown
}

/// How a declared age is known.
///
/// Only an age of 18 or more that is `.verified`, or sent with no source, is
/// taken as showing that the person is an adult. An estimated, self-declared or
/// unknown age of 18 or more is not: the conversation is analysed as if that
/// age had not been sent. An age under 18 is always used. Send a source only
/// with the age it describes.
public enum AgeSource: String, Codable, Sendable, CaseIterable {
    case verified
    case estimated
    case selfDeclared = "self_declared"
    case unknown
}

/// Analysis types for batch and quick analysis.
public enum AnalysisType: String, Codable, Sendable {
    case bullying
    case unsafe
    case grooming
    case emotions
    case voice
    case image
}

/// A response value the API may add to over time. A value this SDK version
/// doesn't recognise decodes as `unknown` instead of failing the whole response.
public protocol UnknownDecodable: RawRepresentable, Decodable where RawValue == String {
    static var unknown: Self { get }
}

public extension UnknownDecodable {
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .unknown
    }
}

/// Severity levels that include `none`, used for detection levels and visual,
/// document and overall media analysis.
public enum ContentSeverity: String, Codable, Sendable, UnknownDecodable {
    case none
    case low
    case medium
    case high
    case critical
    /// A level this SDK version doesn't know. Response-only: don't send it to
    /// the API, and don't place it in a severity ordering.
    case unknown
}

/// The action Tuteliq recommends, ordered weakest to strongest.
///
/// This is the field to branch on: it is stable across releases and safe to
/// `switch` over. Human-readable guidance lives in `actionDetail`, never here.
///
/// - `none`: no signal
/// - `monitor`: log it, no human needed
/// - `flagForReview`: queue for a moderator
/// - `block`: withhold or limit the content
/// - `immediateIntervention`: crisis path
/// - `supportiveOutreach`, only for a request that set `supportiveOutreach`: a
///   disclosure of a harm happening now, in place of `flagForReview`. A person
///   should respond with support, not enforcement. It ranks with `flagForReview`.
///
/// Decoding maps the spellings older API versions used (`no_action`,
/// `flag_for_moderator`) onto their current rungs. A value this SDK does not
/// recognise decodes as `flagForReview` rather than failing or vanishing, so
/// an unfamiliar verdict from a newer API still reaches a human.
public enum RecommendedAction: String, Codable, Sendable, CaseIterable, Comparable {
    case none
    case monitor
    case flagForReview = "flag_for_review"
    case block
    case immediateIntervention = "immediate_intervention"
    case supportiveOutreach = "supportive_outreach"

    private var rank: Int {
        switch self {
        case .none: return 0
        case .monitor: return 1
        case .flagForReview: return 2
        case .block: return 3
        case .immediateIntervention: return 4
        // A person should still respond, with support rather than enforcement.
        case .supportiveOutreach: return 2
        }
    }

    public static func < (lhs: RecommendedAction, rhs: RecommendedAction) -> Bool {
        lhs.rank < rhs.rank
    }

    /// True for `flagForReview` and stronger: the verdict warrants a human looking at it.
    ///
    /// Branch on this rather than on `isBullying` / `unsafe` / a `.low` grooming
    /// risk, all of which fire on monitor-only cases and over-alert.
    public var isActionable: Bool {
        self >= .flagForReview
    }

    /// Normalise a raw API value, mapping legacy spellings. Returns `nil` for an unrecognised value.
    public init?(apiValue: String) {
        switch apiValue {
        case "no_action": self = .none
        case "flag_for_moderator": self = .flagForReview
        default: self.init(rawValue: apiValue)
        }
    }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = RecommendedAction(apiValue: raw) ?? .flagForReview
    }

    /// The strongest of the given actions (`nil`s skipped), or `.none` when there are none.
    ///
    /// On a tie with `supportiveOutreach`, `flagForReview` wins: another result
    /// asking for review must not be routed to the support lane.
    public static func strongest(_ actions: [RecommendedAction?]) -> RecommendedAction {
        actions.compactMap { $0 }.reduce(RecommendedAction.none) { best, action in
            action.rank > best.rank || (action.rank == best.rank && action == .flagForReview) ? action : best
        }
    }
}

/// Direction of travel across a conversation, reported alongside `trajectoryRisk`.
///
/// `declining` is not the same as safe: `trajectoryRisk` stays anchored on the
/// worst turn seen and decays only slowly.
public enum ConversationTrajectory: String, Codable, Sendable {
    case rising
    case stable
    case declining
    case none
}

/// How prior conversation state was sourced on a continuation-aware endpoint.
public enum StateSource: String, Codable, Sendable {
    /// Decoded from a continuation token.
    case token
    /// No prior state.
    case fresh
    /// `resetConversation` forced a restart.
    case reset
}

/// Minimum severity at which a positive detection carries crisis-support resources.
/// Critical always does. The API default is `.high`.
public enum SupportThreshold: String, Codable, Sendable {
    case low
    case medium
    case high
    case critical
}

/// Analysis types available for voice/audio analysis.
public enum VoiceAnalysisType: String, Codable, Sendable {
    case bullying
    case unsafe
    case grooming
    case emotions
    case all
}

/// Analysis types available for image analysis.
public enum ImageAnalysisType: String, Codable, Sendable {
    case bullying
    case unsafe
    case emotions
    case all
}

/// Webhook event types for notification subscriptions.
public enum WebhookEventType: String, Codable, Sendable {
    case incidentCritical = "incident.critical"
    case incidentHigh = "incident.high"
    case groomingDetected = "grooming.detected"
    case selfHarmDetected = "self_harm.detected"
    case bullyingSevere = "bullying.severe"
    case verificationCompleted = "verification.completed"
    case minorDetected = "minor.detected"
    case csamDetected = "csam.detected"
    case csamCritical = "csam.critical"
}

/// Supported language codes for content analysis.
/// English is stable; all others are beta.
public enum Language: String, Codable, Sendable, CaseIterable {
    case en, es, pt, uk, sv, no, da, fi, de, fr
    case nl, pl, it, tr, ro, el, cs, hu, bg, hr, sk, lt, lv, et, sl, mt, ga
}

/// Language support maturity status.
public enum LanguageStatus: String, Codable, Sendable {
    case stable
    case beta
}

/// Detection endpoint identifiers for multi-endpoint analysis.
public enum Detection: String, Codable, Sendable {
    case bullying
    case grooming
    case unsafe
    case socialEngineering = "social-engineering"
    case appFraud = "app-fraud"
    case romanceScam = "romance-scam"
    case muleRecruitment = "mule-recruitment"
    case gamblingHarm = "gambling-harm"
    case coerciveControl = "coercive-control"
    case vulnerabilityExploitation = "vulnerability-exploitation"
    case radicalisation
    case distressSignals = "distress-signals"
    case tfgbv
    case syntheticContent = "synthetic-content"
}

/// Detection endpoint identifiers for document analysis.
public enum DocumentEndpointName: String, Codable, Sendable {
    case unsafe
    case bullying
    case grooming
    case socialEngineering = "social-engineering"
    case coerciveControl = "coercive-control"
    case radicalisation
    case romanceScam = "romance-scam"
    case muleRecruitment = "mule-recruitment"
}

/// Subscription tier levels.
public enum Tier: String, Codable, Sendable {
    case starter
    case indie
    case pro
    case business
    case enterprise
}

/// Verification mode for age/identity verification.
public enum VerificationMode: String, Codable, Sendable {
    case age
    case identity
}

/// Document types accepted for verification.
public enum DocumentType: String, Codable, Sendable {
    case passport
    case nationalId = "national_id"
    case driversLicense = "drivers_license"
}

/// The country a document was issued in, for ``CreateVerificationSessionInput/documentCountry``
/// and ``VerificationSessionClient/documentCountry``. The countries whose documents the API reads.
///
/// A hint for reading the document, never an override: the document's own country wins, and the
/// hint only fills in where the document names none (most driving licences). It is the document's
/// country, not where the end user lives.
public enum DocumentCountry: String, Codable, Sendable, CaseIterable {
    // The European Union
    case austria = "AT"
    case belgium = "BE"
    case bulgaria = "BG"
    case croatia = "HR"
    case cyprus = "CY"
    case czechia = "CZ"
    case denmark = "DK"
    case estonia = "EE"
    case finland = "FI"
    case france = "FR"
    case germany = "DE"
    case greece = "GR"
    case hungary = "HU"
    case ireland = "IE"
    case italy = "IT"
    case latvia = "LV"
    case lithuania = "LT"
    case luxembourg = "LU"
    case malta = "MT"
    case netherlands = "NL"
    case poland = "PL"
    case portugal = "PT"
    case romania = "RO"
    case slovakia = "SK"
    case slovenia = "SI"
    case spain = "ES"
    case sweden = "SE"
    // The rest of Europe
    case unitedKingdom = "GB"
    case unitedStates = "US"
    case norway = "NO"
    case iceland = "IS"
    case switzerland = "CH"
    case liechtenstein = "LI"
    case northMacedonia = "MK"
    // The Americas
    case canada = "CA"
    case mexico = "MX"
    case brazil = "BR"
    case argentina = "AR"
    case chile = "CL"
    case colombia = "CO"
    case peru = "PE"
    case ecuador = "EC"
    case uruguay = "UY"
    // Asia, Oceania and Africa
    case australia = "AU"
    case newZealand = "NZ"
    case japan = "JP"
    case southKorea = "KR"
    case china = "CN"
    case taiwan = "TW"
    case india = "IN"
    case thailand = "TH"
    case israel = "IL"
    case turkey = "TR"
    case southAfrica = "ZA"

    /// The country for an ISO 3166-1 alpha-2 code in any case, such as a `Locale` region (`"SE"`).
    /// `"UK"` is read as the United Kingdom. `nil` for a country the API does not read documents from.
    public init?(isoCode: String) {
        let code = isoCode.trimmingCharacters(in: .whitespaces).uppercased()
        self.init(rawValue: code == "UK" ? "GB" : code)
    }

    /// The country's name in `locale`, for a country picker.
    public func localizedName(in locale: Locale = .current) -> String {
        locale.localizedString(forRegionCode: rawValue) ?? rawValue
    }
}

/// Verification result status.
public enum VerificationStatus: String, Codable, Sendable {
    case verified
    case failed
    case needsReview = "needs_review"
}

/// Verification session status.
///
/// A session cancelled with ``Tuteliq/cancelVerificationSession(id:)`` reports `expired`.
public enum VerificationSessionStatus: String, Codable, Sendable {
    case pending
    case inProgress = "in_progress"
    /// The user must supply (or re-supply) a document before the session can continue.
    case documentRequired = "document_required"
    case completed
    case failed
    case expired
    case cancelled
}

// MARK: - 2.x names

@available(*, deprecated, renamed: "flagForReview")
public extension RecommendedAction {
    /// The 2.x name of ``flagForReview``.
    static var flagForModerator: RecommendedAction {
        .flagForReview
    }
}

@available(*, deprecated, renamed: "nationalId")
public extension DocumentType {
    /// The 2.x name of ``nationalId``.
    static var idCard: DocumentType {
        .nationalId
    }
}
