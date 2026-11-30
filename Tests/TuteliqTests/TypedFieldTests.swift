@testable import Tuteliq
import XCTest

/// Fields the API sends from a fixed set of values decode as enums. A value a
/// newer API adds must not fail the response for an app already in users' hands.
final class TypedFieldTests: XCTestCase {
    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    // MARK: - Severity levels

    func testSeverityLevelsDecodeAndAnUnknownLevelIsUnknown() throws {
        XCTAssertEqual(try decode(ContentSeverity.self, #""none""#), ContentSeverity.none)
        XCTAssertEqual(try decode(ContentSeverity.self, #""critical""#), .critical)
        XCTAssertEqual(try decode(ContentSeverity.self, #""severe""#), .unknown)
    }

    func testADetectionLevelDecodes() throws {
        let json = #"{"endpoint":"social-engineering","detected":false,"severity":0.05,"confidence":0,"risk_score":0.05,"level":"none","categories":[],"evidence":[],"recommended_action":"none","rationale":"Safe content","credits_used":2,"processing_time_ms":0}"#
        XCTAssertEqual(try decode(DetectionResult.self, json).level, ContentSeverity.none)
        let newer = json.replacingOccurrences(of: #""level":"none""#, with: #""level":"extreme""#)
        XCTAssertEqual(try decode(DetectionResult.self, newer).level, .unknown)
    }

    func testTheUnsafeRiskLevelDecodes() throws {
        let json = #"{"unsafe":true,"categories":["violence"],"severity":"high","confidence":0.9,"risk_score":0.8,"risk_level":"high","recommended_action":"flag_for_review"}"#
        XCTAssertEqual(try decode(UnsafeResult.self, json).riskLevel, .high)
        let without = json.replacingOccurrences(of: #""risk_level":"high","#, with: "")
        XCTAssertNil(try decode(UnsafeResult.self, without).riskLevel)
    }

    func testAFlaggedPageSeverityDecodesAndAnUnknownOneIsUnknown() throws {
        let json = #"{"page_number":2,"risk_score":0.7,"severity":"high","detected_endpoints":["unsafe"]}"#
        XCTAssertEqual(try decode(DocumentFlaggedPage.self, json).severity, .high)
        let newer = json.replacingOccurrences(of: #""severity":"high""#, with: #""severity":"severe""#)
        XCTAssertEqual(try decode(DocumentFlaggedPage.self, newer).severity, .unknown)
    }

    func testASyntheticTextLevelDecodesAndAnUnknownOneIsUnknown() throws {
        let json = #"{"endpoint":"synthetic-text","detected":true,"severity":0.6,"level":"medium","classification":"suspected_synthetic","confidence":0.7,"risk_score":0.6,"categories":[],"recommended_action":"none","rationale":"r"}"#
        XCTAssertEqual(try decode(SyntheticTextResult.self, json).level, .medium)
        let newer = json.replacingOccurrences(of: #""level":"medium""#, with: #""level":"extreme""#)
        XCTAssertEqual(try decode(SyntheticTextResult.self, newer).level, .unknown)
    }

    func testAnUnknownSeverityReEncodesAsItsRawValue() throws {
        // A cached result re-encodes the raw value; `unknown` is response-only.
        let encoded = try JSONEncoder().encode([ContentSeverity.unknown])
        XCTAssertEqual(String(data: encoded, encoding: .utf8), #"["unknown"]"#)
    }

    // MARK: - Verification

    func testDocumentQualityDecodes() throws {
        let poor = try decode(DocumentValidationResult.self, #"{"valid":true,"quality":"poor","issues":["Glare"],"retained":true}"#)
        XCTAssertEqual(poor.quality, .poor)
        let newer = try decode(DocumentValidationResult.self, #"{"valid":true,"quality":"blurry","issues":[],"retained":false}"#)
        XCTAssertEqual(newer.quality, .unknown)
        XCTAssertTrue(newer.valid)
    }

    func testTheSessionVerificationModeDecodes() throws {
        let json = #"{"session_id":"vs_1","mobile_url":"https://verify.tuteliq.ai/s/1","expires_at":1767225600000,"mode":"age","verification_mode":"liveness_only"}"#
        XCTAssertEqual(try decode(VerificationSession.self, json).verificationMode, .livenessOnly)
    }

    func testAnUnknownModeOrChipPolicyDoesNotFailSessionCreation() throws {
        let json = #"{"session_id":"vs_1","mobile_url":"https://verify.tuteliq.ai/s/1","expires_at":1767225600000,"mode":"age","verification_mode":"document_only","chip_policy":"always"}"#
        let session = try decode(VerificationSession.self, json)
        XCTAssertEqual(session.sessionId, "vs_1")
        XCTAssertNil(session.verificationMode)
        XCTAssertNil(session.chipPolicy)
    }

    // MARK: - Inputs

    func testVoiceStreamAnalysisTypesAreSentAsTheirValues() {
        let payload = VoiceStreamSession.configPayload(VoiceStreamConfig(intervalSeconds: 10, analysisTypes: [.bullying, .grooming]))
        XCTAssertEqual(payload["analysis_types"] as? [String], ["bullying", "grooming"])
        XCTAssertNil(VoiceStreamSession.configPayload(VoiceStreamConfig())["analysis_types"])
    }

    func testThePolicyOverrideSeverityIsSentAsItsValue() throws {
        let action = PolicyRuleAction(type: .escalate, overrideSeverity: .high)
        let body = try JSONSerialization.jsonObject(with: JSONEncoder().encode(action)) as? [String: Any]
        XCTAssertEqual(body?["override_severity"] as? String, "high")
    }

    func testARuleWithAnUnknownOverrideSeverityStillDecodes() throws {
        let action = try decode(PolicyRuleAction.self, #"{"type":"escalate","escalate_to":"team","override_severity":"urgent"}"#)
        XCTAssertEqual(action.escalateTo, "team")
        XCTAssertNil(action.overrideSeverity)
        XCTAssertEqual(try decode(PolicyRuleAction.self, #"{"type":"escalate","override_severity":"low"}"#).overrideSeverity, .low)
    }
}
