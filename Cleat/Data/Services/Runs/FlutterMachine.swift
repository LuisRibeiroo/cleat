import Foundation

/// The protocol of `flutter run --machine`: one `[{...}]` per line, both ways.
enum FlutterMachine {
    enum Message {
        case event(String, [String: Any])
        case response(id: Int, error: String?)
    }

    static func message(from line: String) -> Message? {
        guard line.hasPrefix("[{"), line.hasSuffix("}]"),
              let list = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [[String: Any]],
              let object = list.first else { return nil }
        if let name = object["event"] as? String {
            return .event(name, object["params"] as? [String: Any] ?? [:])
        }
        guard let id = object["id"] as? Int else { return nil }
        return .response(id: id, error: error(in: object))
    }

    private static func error(in response: [String: Any]) -> String? {
        if let error = response["error"] { return String(describing: error) }
        guard let result = response["result"] as? [String: Any], let code = result["code"] as? Int, code != 0
        else { return nil }
        return result["message"] as? String ?? "Failed with code \(code)."
    }

    static func command(id: Int, method: String, params: [String: Any]) -> Data {
        let command: [[String: Any]] = [["id": id, "method": method, "params": params]]
        var data = (try? JSONSerialization.data(withJSONObject: command)) ?? Data()
        data.append(UInt8(ascii: "\n"))
        return data
    }
}
