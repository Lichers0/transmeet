import XCTest
@testable import Granola

final class DeepgramClientTests: XCTestCase {

    func testParseInterimResult() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [0, 2],
            "duration": 1.5,
            "start": 10.0,
            "is_final": false,
            "channel": {
                "alternatives": [{
                    "transcript": "hello world",
                    "confidence": 0.85,
                    "words": [
                        {"word": "hello", "start": 10.0, "end": 10.5, "confidence": 0.9, "speaker": 0},
                        {"word": "world", "start": 10.5, "end": 11.0, "confidence": 0.8, "speaker": 0}
                    ]
                }]
            }
        }
        """
        let result = try XCTUnwrap(DeepgramClient.parseResponse(Data(json.utf8)))
        XCTAssertEqual(result.transcript, "hello world")
        XCTAssertEqual(result.isFinal, false)
        XCTAssertEqual(result.channel, 0)
        XCTAssertEqual(result.speaker, "Speaker 0")
        XCTAssertEqual(result.confidence, 0.85, accuracy: 0.01)
        XCTAssertEqual(result.startTime, 10.0, accuracy: 0.01)
        XCTAssertEqual(result.endTime, 11.5, accuracy: 0.01)
    }

    func testParseFinalResult() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [1, 2],
            "duration": 2.0,
            "start": 5.0,
            "is_final": true,
            "channel": {
                "alternatives": [{
                    "transcript": "the budget is 50k",
                    "confidence": 0.95,
                    "words": [
                        {"word": "the", "start": 5.0, "end": 5.2, "confidence": 0.9, "speaker": 1},
                        {"word": "budget", "start": 5.2, "end": 5.6, "confidence": 0.95, "speaker": 1},
                        {"word": "is", "start": 5.6, "end": 5.7, "confidence": 0.98, "speaker": 1},
                        {"word": "50k", "start": 5.7, "end": 6.0, "confidence": 0.92, "speaker": 1}
                    ]
                }]
            }
        }
        """
        let result = try XCTUnwrap(DeepgramClient.parseResponse(Data(json.utf8)))
        XCTAssertEqual(result.isFinal, true)
        XCTAssertEqual(result.channel, 1)
        XCTAssertEqual(result.speaker, "Speaker 1")
        XCTAssertEqual(result.startTime, 5.0, accuracy: 0.01)
        XCTAssertEqual(result.endTime, 7.0, accuracy: 0.01)
        XCTAssertEqual(result.confidence, 0.95, accuracy: 0.01)
    }

    func testParseEmptyTranscript() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [0, 2],
            "duration": 1.0,
            "start": 0.0,
            "is_final": false,
            "channel": {
                "alternatives": [{
                    "transcript": "",
                    "confidence": 0.0,
                    "words": []
                }]
            }
        }
        """
        let result = try DeepgramClient.parseResponse(Data(json.utf8))
        XCTAssertNil(result)
    }

    func testParseMetadataMessage() throws {
        let json = """
        {"type": "Metadata", "request_id": "abc-123"}
        """
        let result = try DeepgramClient.parseResponse(Data(json.utf8))
        XCTAssertNil(result)
    }

    func testParseMultipleSpeakers() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [0, 2],
            "duration": 3.0,
            "start": 0.0,
            "is_final": true,
            "channel": {
                "alternatives": [{
                    "transcript": "yes I agree with that",
                    "confidence": 0.90,
                    "words": [
                        {"word": "yes", "start": 0.0, "end": 0.3, "confidence": 0.9, "speaker": 0},
                        {"word": "I", "start": 0.3, "end": 0.4, "confidence": 0.95, "speaker": 1},
                        {"word": "agree", "start": 0.4, "end": 0.7, "confidence": 0.92, "speaker": 1},
                        {"word": "with", "start": 0.7, "end": 0.9, "confidence": 0.88, "speaker": 1},
                        {"word": "that", "start": 0.9, "end": 1.2, "confidence": 0.91, "speaker": 1}
                    ]
                }]
            }
        }
        """
        let result = try XCTUnwrap(DeepgramClient.parseResponse(Data(json.utf8)))
        // Speaker 1 appears 4 times vs Speaker 0 once, so dominant is Speaker 1
        XCTAssertEqual(result.speaker, "Speaker 1")
    }

    func testParseNoWords() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [0, 1],
            "duration": 1.0,
            "start": 2.0,
            "is_final": true,
            "channel": {
                "alternatives": [{
                    "transcript": "hello",
                    "confidence": 0.80
                }]
            }
        }
        """
        let result = try XCTUnwrap(DeepgramClient.parseResponse(Data(json.utf8)))
        XCTAssertEqual(result.transcript, "hello")
        // No words array means no speaker information
        XCTAssertNil(result.speaker)
    }
}
