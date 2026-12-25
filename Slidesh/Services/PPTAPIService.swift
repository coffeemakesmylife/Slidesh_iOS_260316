//
//  PPTAPIService.swift
//  Slidesh
//
//  AIPPT 接口服务：筛选选项 + 分页查询模板
//

import Foundation
import UIKit

class PPTAPIService {

    static let shared = PPTAPIService()
    private init() {}

    // 模板及 PPT 生成接口专用 appId，固定不变
    private let pptAppId   = "6744651694"
    // 运行时从 AppConfig 读取（由 StartupViewController 拉取配置后写入）
    private var baseURL: String { AppConfig.pptBaseURL }

    // RSA 公钥——用于解密服务端用私钥签名的响应数据
    private let publicKey = """
    -----BEGIN PUBLIC KEY-----
    MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCZjwQxE/33I+E+WWPNbvcrq/yPHVFGXOonC8evV2OkCs7rDCCXCW2pwoy5MF5cfDVXqoLzkP4L3X8kXgsEribUztfpp3I34BSushpfrHLghbTKr6WGWTl+jOmNQgHNertkdDd1pLshneVcV7JGBWsP2yZ4uwmYSqBQgK8idk58PwIDAQAB
    -----END PUBLIC KEY-----
    """

    // MARK: - 公开接口

    /// 创建 PPT 任务（主题输入，type=1），返回 taskId，回调在主线程
    func createTask(subject: String, completion: @escaping (Result<String, Error>) -> Void) {
        let uuid = AppDelegate.getCurrentUserId() ?? "temp"
        let params = ["type": "1", "appId": pptAppId, "uuid": uuid, "subject": subject]
        post(path: "/v1/api/ai/ppt/v2/createTask", params: params) { result in
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let raw):
                // taskId 可能是解密后的字符串，也可能封装在字典里
                if let taskId = raw as? String, !taskId.isEmpty {
                    completion(.success(taskId))
                } else if let dict = raw as? [String: Any],
                          let taskId = dict["taskId"] as? String ?? dict["id"] as? String {
                    completion(.success(taskId))
                } else {
                    completion(.failure(APIError.parseTaskIdFailed))
                }
            }
        }
    }

    /// 流式生成大纲内容（SSE），onChunk 实时回调增量文本，onComplete 返回完整 markdown，均在主线程
    @discardableResult
    func generateContent(
        taskId:   String,
        language: String   = LanguageManager.shared.apiLanguageCode,
        length:   String   = "medium",
        scene:    String   = "",
        audience: String   = "",
        prompt:   String?  = nil,
        onChunk:    @escaping (String) -> Void,
        onComplete: @escaping (String) -> Void,
        onError:    @escaping (Error) -> Void
    ) -> URLSessionDataTask {
        let uuid = AppDelegate.getCurrentUserId() ?? "temp"

        var body: [String: Any] = [
            "taskId":   taskId,
            "appId":    pptAppId,
            "uuid":     uuid,
            "language": language,
            "length":   length,
        ]
        if !scene.isEmpty    { body["scene"]    = scene }
        if !audience.isEmpty { body["audience"] = audience }
        if let p = prompt, !p.isEmpty { body["prompt"] = p }

        guard let url      = URL(string: baseURL + "/v1/api/ai/ppt/v2/generateContent"),
              let bodyData = try? JSONSerialization.data(withJSONObject: body) else {
            DispatchQueue.main.async { onError(APIError.invalidURL) }
            // 返回一个已挂起的占位任务（不会发起请求）
            return URLSession.shared.dataTask(with: URLRequest(url: URL(string: "about:blank")!))
        }

        var request = URLRequest(url: url, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("application/json",    forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream",   forHTTPHeaderField: "Accept")
        request.httpBody = bodyData

        // 将 RSA 解密能力以闭包形式传入 SSEDelegate，避免暴露私有 key
        let decrypt: (String) -> String? = { [weak self] encrypted in
            guard let self else { return nil }
            let decoded = encrypted.removingPercentEncoding ?? encrypted
            return RSAHelper.decryptString(decoded, publicKey: self.publicKey)
        }
        let delegate = SSEDelegate(decrypt: decrypt, onChunk: onChunk, onComplete: onComplete, onError: onError)
        let session  = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        let task     = session.dataTask(with: request)
        task.resume()
        return task
    }

    /// 同步用户编辑后的大纲到服务端（SSE），onComplete 返回完整 markdown，回调在主线程
    @discardableResult
    func updateContent(
        taskId:     String,
        markdown:   String,
        question:   String?  = nil,
        onComplete: @escaping (String) -> Void,
        onError:    @escaping (Error)  -> Void
    ) -> URLSessionDataTask {
        let uuid = AppDelegate.getCurrentUserId() ?? "temp"
        var body: [String: Any] = [
            "taskId":   taskId,
            "markdown": markdown,
            "appId":    pptAppId,
            "uuid":     uuid,
        ]
        if let q = question, !q.isEmpty { body["question"] = q }

        guard let url      = URL(string: baseURL + "/v1/api/ai/ppt/v2/updateContent"),
              let bodyData = try? JSONSerialization.data(withJSONObject: body) else {
            DispatchQueue.main.async { onError(APIError.invalidURL) }
            return URLSession.shared.dataTask(with: URLRequest(url: URL(string: "about:blank")!))
        }
        var request = URLRequest(url: url, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("application/json",  forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = bodyData

        let decrypt: (String) -> String? = { [weak self] encrypted in
            guard let self else { return nil }
            let decoded = encrypted.removingPercentEncoding ?? encrypted
            return RSAHelper.decryptString(decoded, publicKey: self.publicKey)
        }
        // chunk 丢弃，仅关注完成事件
        let delegate = SSEDelegate(decrypt: decrypt, onChunk: { _ in }, onComplete: onComplete, onError: onError)
        let session  = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        let task     = session.dataTask(with: request)
        task.resume()
        return task
    }

    /// 生成 PPT 文件，taskId + templateId + markdown → pptId，回调在主线程
    func generatePptx(
        taskId:     String,
        templateId: String,
        markdown:   String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        let uuid = AppDelegate.getCurrentUserId() ?? "temp"
        let body: [String: Any] = [
            "taskId":     taskId,
            "templateId": templateId,
            "markdown":   markdown,
            "appId":      pptAppId,
            "uuid":       uuid,
        ]
        postJSON(path: "/v1/api/ai/ppt/v2/generatePptx", body: body) { result in
            switch result {
            case .success(let raw):
                let pptId = (raw as? String)
                    ?? ((raw as? [String: Any])?["pptId"] as? String)
                    ?? ""
                completion(.success(pptId))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// 加载已生成 PPT 的详情（fileUrl / status 等），回调在主线程
    func loadPPT(pptId: String, completion: @escaping (Result<PPTInfo, Error>) -> Void) {
        let uuid = AppDelegate.getCurrentUserId() ?? "temp"
        post(path: "/v1/api/ai/ppt/load/\(pptId)",
             params: ["appId": pptAppId, "uuid": uuid]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let raw):
                if let info = self.parsePPTInfo(raw) {
                    completion(.success(info))
                } else {
                    completion(.failure(APIError.noData))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// 为已生成的 PPT 更换模板，回调在主线程
    func updateTemplate(pptId: String, templateId: String,
                        completion: @escaping (Result<Void, Error>) -> Void) {
        let uuid = AppDelegate.getCurrentUserId() ?? "temp"
        post(path: "/v1/api/ai/ppt/templates-update", params: [
            "pptId": pptId, "templateId": templateId, "appId": pptAppId, "uuid": uuid,
        ]) { result in
            switch result {
            case .success: completion(.success(()))
            case .failure(let error): completion(.failure(error))
            }
        }
    }

    /// 查询当前用户已生成的 PPT 列表（含 coverUrl），回调在主线程
    func listMyPPTs(page: Int = 1, pageSize: Int = 50,
                    completion: @escaping (Result<[PPTInfo], Error>) -> Void) {
        let uuid = AppDelegate.getCurrentUserId() ?? "temp"
        post(path: "/v1/api/ai/ppt/list-me", params: [
            "appId": pptAppId, "uuid": uuid,
            "currentPage": "\(page)", "pageSize": "\(pageSize)",
        ]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let raw):
                let list = (raw as? [[String: Any]] ?? []).compactMap { self.parsePPTInfo($0) }
                completion(.success(list))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// 获取筛选选项（分类 / 风格 / 颜色），回调在主线程
    func fetchOptions(completion: @escaping (Result<[PPTOption], Error>) -> Void) {
        post(path: "/v1/api/ai/ppt/templates-options",
             params: ["appId": pptAppId, "lang": "zh"]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let raw):
                completion(.success(self.parseOptions(raw)))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// 分页查询 PPT 模板，空字符串筛选参数表示不过滤，回调在主线程
    func fetchTemplates(
        category:   String?,
        style:      String?,
        themeColor: String?,
        page:       Int,
        pageSize:   Int = 20,
        completion: @escaping (Result<[PPTTemplate], Error>) -> Void
    ) {
        var params: [String: String] = [
            "appId":       pptAppId,
            "currentPage": "\(page)",
            "pageSize":    "\(pageSize)"
        ]
        if let c = category,   !c.isEmpty { params["category"]   = c }
        if let s = style,      !s.isEmpty { params["style"]      = s }
        if let t = themeColor, !t.isEmpty { params["themeColor"] = t }

        post(path: "/v1/api/ai/ppt/templates", params: params) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let raw):
                completion(.success(self.parseTemplates(raw)))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    // MARK: - 私有：网络请求

    private func post(
        path: String,
        params: [String: String],
        completion: @escaping (Result<Any, Error>) -> Void
    ) {
        guard let url = URL(string: baseURL + path) else {
            DispatchQueue.main.async { completion(.failure(APIError.invalidURL)) }
            return
        }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = params
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            if let error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data, let self else {
                DispatchQueue.main.async { completion(.failure(APIError.noData)) }
                return
            }
            // 先检查业务错误码，透传服务端错误信息
            if let serverErr = Self.extractServerError(data) {
                DispatchQueue.main.async { completion(.failure(serverErr)) }
                return
            }
            if let decrypted = self.decryptResponse(data) {
                DispatchQueue.main.async { completion(.success(decrypted)) }
            } else {
                DispatchQueue.main.async { completion(.failure(APIError.decryptFailed)) }
            }
        }.resume()
    }

    // MARK: - 私有：JSON body POST

    /// JSON body 的通用 POST，解密逻辑与 post() 一致
    private func postJSON(
        path:       String,
        body:       [String: Any],
        completion: @escaping (Result<Any, Error>) -> Void
    ) {
        guard let url      = URL(string: baseURL + path),
              let bodyData = try? JSONSerialization.data(withJSONObject: body) else {
            DispatchQueue.main.async { completion(.failure(APIError.invalidURL)) }
            return
        }
        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = bodyData

        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            if let error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data, let self else {
                DispatchQueue.main.async { completion(.failure(APIError.noData)) }
                return
            }
            // 先检查业务错误码，透传服务端错误信息
            if let serverErr = Self.extractServerError(data) {
                DispatchQueue.main.async { completion(.failure(serverErr)) }
                return
            }
            if let decrypted = self.decryptResponse(data) {
                DispatchQueue.main.async { completion(.success(decrypted)) }
            } else {
                DispatchQueue.main.async { completion(.failure(APIError.decryptFailed)) }
            }
        }.resume()
    }

    /// 解析响应中的业务错误码，返回包含 msg 的错误；code==0/200（成功）或解析失败返回 nil
    private static func extractServerError(_ data: Data) -> APIError? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = json["code"] as? Int,
              code != 0 && code != 200 else { return nil }
        let msg = json["msg"] as? String ?? String(format: NSLocalizedString("服务器错误（code: %d）", comment: ""), code)
        print("❌ 服务端错误 code=\(code)：\(msg)")
        return .serverError(msg)
    }

    // MARK: - 私有：RSA 解密

    /// 响应格式：{"code":0, "newslist":"<URL编码的Base64 RSA密文>"}
    /// newslist 解密后为 JSON 数组
    private func decryptResponse(_ data: Data) -> Any? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            print("❌ 响应 JSON 解析失败，原始内容：\(String(data: data, encoding: .utf8) ?? "-")")
            return nil
        }
        guard let encrypted = json["newslist"] as? String else {
            print("❌ newslist 字段缺失，响应：\(json)")
            return nil
        }
        let decoded = encrypted.removingPercentEncoding ?? encrypted
        guard let decrypted = RSAHelper.decryptString(decoded, publicKey: publicKey) else {
            print("❌ RSA 解密失败")
            return nil
        }
        guard let resultData = decrypted.data(using: .utf8),
              let result = try? JSONSerialization.jsonObject(with: resultData) else {
            print("❌ 解密后 JSON 解析失败：\(decrypted.prefix(200))")
            return nil
        }
        return result
    }

    // MARK: - 私有：JSON → Model

    /// options 响应格式为字典 {category:[...], style:[...], themeColor:[...]}，按 key 分组展平
    private func parseOptions(_ raw: Any) -> [PPTOption] {
        guard let grouped = raw as? [String: Any] else { return [] }
        var options: [PPTOption] = []
        for (type, items) in grouped {
            guard let arr = items as? [[String: Any]] else { continue }
            for item in arr {
                guard let name  = item["name"]  as? String,
                      let value = item["value"] as? String
                else { continue }
                options.append(PPTOption(name: name, type: type, value: value))
            }
        }
        return options
    }

    private func parsePPTInfo(_ raw: Any) -> PPTInfo? {
        guard let dict = raw as? [String: Any],
              let pptId = dict["pptId"] as? String else { return nil }
        return PPTInfo(
            pptId:      pptId,
            taskId:     dict["taskId"]     as? String,
            subject:    dict["subject"]    as? String,
            fileUrl:    dict["fileUrl"]    as? String,
            coverUrl:   dict["coverUrl"]   as? String,
            status:     dict["status"]     as? String,
            total:      dict["total"]      as? Int,
            createTime: dict["createTime"] as? String
        )
    }

    private func parseTemplates(_ raw: Any) -> [PPTTemplate] {
        guard let arr = raw as? [[String: Any]] else { return [] }
        #if DEBUG
        if let first = arr.first {
            print("🖼 模板首条原始字段：\(first)")
            print("🖼 coverUrl 示例：\(first["coverUrl"] ?? "nil")")
        }
        #endif
        return arr.compactMap { dict in
            guard let id       = dict["id"]       as? String,
                  let coverUrl = dict["coverUrl"] as? String,
                  let subject  = dict["subject"]  as? String
            else { return nil }
            return PPTTemplate(
                id:         id,
                type:       dict["type"]       as? Int    ?? 1,
                coverUrl:   coverUrl,
                category:   dict["category"]   as? String ?? "",
                style:      dict["style"]      as? String ?? "",
                themeColor: dict["themeColor"] as? String ?? "",
                subject:    subject,
                num:        dict["num"]        as? Int    ?? 0,
                createTime: dict["createTime"] as? String ?? ""
            )
        }
    }
}

// MARK: - 错误类型

enum APIError: LocalizedError {
    case invalidURL
    case noData
    case decryptFailed
    case parseTaskIdFailed
    case serverError(String)  // 服务端返回 code != 0

    var errorDescription: String? {
        switch self {
        case .invalidURL:           return NSLocalizedString("无效的请求地址", comment: "")
        case .noData:               return NSLocalizedString("服务器无响应", comment: "")
        case .decryptFailed:        return NSLocalizedString("数据解密失败", comment: "")
        case .parseTaskIdFailed:    return NSLocalizedString("任务创建失败，无法获取 taskId", comment: "")
        case .serverError(let msg): return msg
        }
    }
}

// MARK: - SSE 流式代理

/// 解析 text/event-stream：每条 data: 行是 JSON {"code":200,"result":"<RSA密文>"}
/// decrypt 闭包负责 URL 解码 + RSA 解密，返回明文 markdown 片段
private class SSEDelegate: NSObject, URLSessionDataDelegate {

    private var buffer      = Data()   // 未处理的原始字节
    private var accumulated = ""       // 已拼接的完整明文内容

    private let decrypt:    (String) -> String?
    private let onChunk:    (String) -> Void
    private let onComplete: (String) -> Void
    private let onError:    (Error)  -> Void

    init(decrypt:    @escaping (String) -> String?,
         onChunk:    @escaping (String) -> Void,
         onComplete: @escaping (String) -> Void,
         onError:    @escaping (Error)  -> Void) {
        self.decrypt    = decrypt
        self.onChunk    = onChunk
        self.onComplete = onComplete
        self.onError    = onError
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        buffer.append(data)

        // SSE 事件以 \n\n 分隔
        guard var text = String(data: buffer, encoding: .utf8) else { return }
        while let separatorRange = text.range(of: "\n\n") {
            let event = String(text[..<separatorRange.lowerBound])
            text = String(text[separatorRange.upperBound...])

            for line in event.components(separatedBy: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("data:") else { continue }
                let raw = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                guard raw != "[DONE]", !raw.isEmpty else { continue }

                // 尝试解析 JSON 并解密 result 字段，否则直接使用原始文本
                let plainText: String
                if let jsonData  = raw.data(using: .utf8),
                   let json      = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                   let encrypted = json["result"] as? String,
                   let decrypted = decrypt(encrypted) {
                    plainText = decrypted
                } else {
                    plainText = raw
                }
                guard !plainText.isEmpty else { continue }

                accumulated += plainText
                let copy = plainText
                DispatchQueue.main.async { self.onChunk(copy) }
            }
        }
        // 保留尚未凑成完整事件的剩余数据
        buffer = text.data(using: .utf8) ?? Data()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let final = accumulated
        DispatchQueue.main.async {
            if let error = error {
                self.onError(error)
            } else {
                self.onComplete(final)
            }
        }
    }
}
