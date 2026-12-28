import Foundation

/// عميل واجهة Huawei HiLink المحلية (XML تحت /api/...).
/// يعمل فقط والجوال على شبكة الراوتر نفسه. لا يغيّر IMEI أبداً.
actor HuaweiClient {
    private var host: String = ""
    // مثل الأندرويد GetTokenAndRemove: قائمة توكنات، تُستهلك واحدة من أولها لكل POST
    private var tokens: [String] = []
    private var sessionCookie: String = ""
    private(set) var isLoggedIn = false
    private var username = "admin"
    private var password = ""
    // التوكن يدوّر مع كل رد وهو أحادي الاستخدام؛ الطلبات المتوازية
    // (استطلاع + تحديث + اتصال تلقائي) كانت تتنافس عليه فتنتهي الجلسة فوراً.
    // لذلك كل طلب HTTP يمر بقفل FIFO واحد داخل الـ actor.
    private var loginInProgress = false
    private var loginWaiters: [CheckedContinuation<Void, Never>] = []
    private var lastConnectError: RouterError?
    private var reloginTimes: [Date] = []
    private var reloginInProgress = false
    private var reloginWaiters: [CheckedContinuation<Void, Never>] = []
    private var lastLoginAttemptAt: Date?
    private var lastSuccessfulRequestAt: Date?
    private var requestBusy = false
    private var requestWaiters: [CheckedContinuation<Void, Never>] = []
    private func acquireRequest() async {
        if !requestBusy { requestBusy = true; return }
        await withCheckedContinuation { requestWaiters.append($0) }
    }
    private func releaseRequest() {
        if requestWaiters.isEmpty { requestBusy = false }
        else { requestWaiters.removeFirst().resume() }
    }

    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 12
        cfg.waitsForConnectivity = false
        cfg.httpMaximumConnectionsPerHost = 1
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        cfg.httpCookieAcceptPolicy = .never
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    // MARK: - HTTP الأساسي
    private func request(path: String, method: String = "GET", body: String? = nil, contentType: String = "application/xml", refreshTokens: Bool = false, timeout: TimeInterval = 8, suppressToken: Bool = false) async throws -> String {
        await acquireRequest()
        do {
            let result = try await requestLocked(path: path, method: method, body: body, contentType: contentType, refreshTokens: refreshTokens, timeout: timeout, suppressToken: suppressToken)
            releaseRequest(); return result
        } catch { releaseRequest(); throw error }
    }
    private func requestLocked(path: String, method: String = "GET", body: String? = nil, contentType: String = "application/xml", refreshTokens: Bool = false, timeout: TimeInterval = 8, suppressToken: Bool = false) async throws -> String {
        guard !host.isEmpty, let url = URL(string: "http://\(host)\(path)") else { throw RouterError.badHost }
        var req = URLRequest(url: url)
        req.timeoutInterval = timeout
        req.httpMethod = method
        // دورة التوكن في H155 الحديث (4.0.0.5): POST يستهلك الأول إن وُجد
        // أكثر من واحد ويحتفظ بالأخير إن بقي واحداً فقط؛ وGET يرسل التوكن
        // الوحيد الباقي دون استهلاكه. GET بلا توكن/استهلاك الأخير كانا
        // يرجّعان 125003 (Wrong session token) وقيماً فارغة بعد الدخول.
        if suppressToken {
            // فحص جلسة محفوظة بالكوكي وحده؛ توكن قديم محفوظ قد يرفض جلسة حية.
        } else if method == "POST" {
            req.setValue(contentType, forHTTPHeaderField: "Content-Type")
            if tokens.count > 1 { req.setValue(tokens.removeFirst(), forHTTPHeaderField: "__requestverificationtoken") }
            else if let only = tokens.first { req.setValue(only, forHTTPHeaderField: "__requestverificationtoken") }
        } else if tokens.count == 1, let only = tokens.first {
            req.setValue(only, forHTTPHeaderField: "__requestverificationtoken")
        }
        if !sessionCookie.isEmpty { req.setValue(sessionCookie, forHTTPHeaderField: "Cookie") }
        req.setValue("http://\(host)/html/index.html", forHTTPHeaderField: "Referer")
        req.setValue("http://\(host)", forHTTPHeaderField: "Origin")
        req.setValue("Broswer", forHTTPHeaderField: "_ResponseSource")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.setValue("*/*", forHTTPHeaderField: "Accept")
        if let body { req.httpBody = Data(body.utf8) }
        do {
            let (data, response) = try await session.data(for: req)
            let text = String(data: data, encoding: .utf8) ?? ""
            if let http = response as? HTTPURLResponse {
                // توكنات الرد من POST فقط: Tokenone ثم Tokentwo، أو الهيدر
                // العادي إن غابا (لا الثلاثة معاً). عند الدخول (refreshTokens)
                // تُمسح القائمة القديمة أولاً؛ تراكم توكنات SesTok/challenge
                // القديمة أمام الطازجة كان يجعل أول طلب بعد الدخول يرسل
                // توكناً ميتاً فيُرفض بـ125003. القيمة قد تحمل عدة توكنات
                // مفصولة بـ# فتُفك FIFO.
                if method == "POST" {
                    var fresh: [String] = []
                    for name in ["__RequestVerificationTokenone", "__RequestVerificationTokentwo"] {
                        if let header = http.value(forHTTPHeaderField: name) {
                            fresh += header.split(separator: "#").map(String.init).filter { !$0.isEmpty }
                        }
                    }
                    if fresh.isEmpty, let header = http.value(forHTTPHeaderField: "__RequestVerificationToken") {
                        fresh = header.split(separator: "#").map(String.init).filter { !$0.isEmpty }
                    }
                    if refreshTokens {
                        // لا نمسح التوكن الحالي إن لم يرسل الراوتر بديلاً؛
                        // إرسال authentication بلا توكن كان يسبب 125003.
                        if !fresh.isEmpty { tokens = fresh }
                    } else {
                        for token in fresh where !tokens.contains(token) { tokens.append(token) }
                    }
                    if tokens.count > 64 { tokens.removeFirst(tokens.count - 64) }
                }
                // لا نبدّل الكوكي في challenge_login أبداً: حالة التحدي مرتبطة
                // بكوكي SesTokInfo، وتبديله قبل authentication يرفض الدخول.
                // الالتقاط من الدخول النهائي فقط، أو SesTokInfo إن غاب من الجسم.
                let finalLoginPath = ["/api/user/authentication_login", "/api/user/login"].contains(path)
                    && !text.contains("<error>")
                if (finalLoginPath || (path == "/api/webserver/SesTokInfo" && sessionCookie.isEmpty)),
                   let cookie = http.value(forHTTPHeaderField: "Set-Cookie"),
                   let r = cookie.range(of: "SessionID=") {
                    let tail = cookie[r.lowerBound...]
                    sessionCookie = String(tail.split(separator: ";").first ?? tail[...])
                }
                if method == "POST", isLoggedIn, path != "/api/user/logout" { persistSession() }
                if http.statusCode >= 400 { throw RouterError.http(http.statusCode) }
            }
            if let code = Self.tag("code", in: text), code != "0", text.contains("<error>") {
                if ["100003", "125001", "125002", "125003"].contains(code) {
                    isLoggedIn = false; throw RouterError.sessionExpired(code)
                }
                throw RouterError.api(code)
            }
            lastSuccessfulRequestAt = Date()
            return text
        } catch let e as RouterError { throw e }
        catch let e as URLError where e.code == .timedOut { throw RouterError.timeout }
        catch { throw RouterError.notConnected }
    }

    static func tag(_ name: String, in xml: String) -> String? {
        guard let r = xml.range(of: "<\(name)>"), let e = xml.range(of: "</\(name)>", range: r.upperBound..<xml.endIndex) else { return nil }
        var v = String(xml[r.upperBound..<e.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        for (entity, ch) in [("&amp;#40;", "("), ("&amp;#41;", ")"), ("&#40;", "("), ("&#41;", ")"),
                             ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&amp;", "&")] {
            v = v.replacingOccurrences(of: entity, with: ch)
        }
        return v
    }
    static func blocks(_ name: String, in xml: String) -> [String] {
        var out: [String] = []; var rest = xml[...]
        while let r = rest.range(of: "<\(name)>"), let e = rest.range(of: "</\(name)>", range: r.upperBound..<rest.endIndex) {
            out.append(String(rest[r.upperBound..<e.lowerBound])); rest = rest[e.upperBound...]
        }
        return out
    }
    private func num(_ name: String, in xml: String) -> Double? {
        guard let v = Self.tag(name, in: xml) else { return nil }
        return Double(v.replacingOccurrences(of: "dBm", with: "").replacingOccurrences(of: "dB", with: "").trimmingCharacters(in: .whitespaces))
    }

    // MARK: - الجلسة والدخول
    private func fetchSesTok() async throws {
        // الرد الفعلي: <SesInfo>SessionID=...</SesInfo><TokInfo>...</TokInfo>
        // (لا توجد خانة <SessionID>؛ قراءتها كانت تترك الجلسة بلا كوكي)
        let xml = try await request(path: "/api/webserver/SesTokInfo", timeout: 5, suppressToken: true)
        if let ses = Self.tag("SesInfo", in: xml), !ses.isEmpty {
            sessionCookie = ses.contains("=") ? ses : "SessionID=\(ses)"
        } else if let sid = Self.tag("SessionID", in: xml), !sid.isEmpty {
            sessionCookie = "SessionID=\(sid)"
        }
        if let tok = Self.tag("TokInfo", in: xml), !tok.isEmpty {
            let parts = tok.split(separator: "#").map(String.init).filter { !$0.isEmpty }
            // توكن 64 حرفاً = جزآن؛ الحديث يستخدم آخر 32 للتحدي
            tokens = parts.count == 1 && parts[0].count > 32 ? [String(parts[0].suffix(32))] : parts
        }
        guard !sessionCookie.isEmpty, !tokens.isEmpty else { throw RouterError.loginFailed }
    }

    // جلسة المدير واحدة في H155؛ إغلاق التطبيق لا ينهيها فوراً، والدخول
    // الجديد فوقها يُرفض أو يتأخر. نحفظ الكوكي والتوكنات في Keychain فقط
    // ونعيد استخدامها إن ثبت أنها حية وبنفس البيانات، بدل دخول جديد كل مرة.
    private struct PersistedSession: Codable {
        var cookie: String
        var tokens: [String]
        var passwordFingerprint: String
        var savedAt: Date
    }
    private var sessionAccount: String { "session:\(host):\(username)" }
    private func persistSession() {
        guard isLoggedIn, !host.isEmpty, !sessionCookie.isEmpty, !password.isEmpty else { return }
        let value = PersistedSession(cookie: sessionCookie, tokens: tokens,
                                     passwordFingerprint: Crypto.sha256Hex(password), savedAt: Date())
        if let data = try? JSONEncoder().encode(value), let text = String(data: data, encoding: .utf8) {
            Keychain.save(value: text, account: sessionAccount)
        }
    }
    private func restorePersistedSession() -> Bool {
        guard let text = Keychain.value(account: sessionAccount),
              let data = text.data(using: .utf8),
              let value = try? JSONDecoder().decode(PersistedSession.self, from: data),
              value.passwordFingerprint == Crypto.sha256Hex(password),
              Date().timeIntervalSince(value.savedAt) < 30 * 60,
              !value.cookie.isEmpty else {
            Keychain.delete(account: sessionAccount)
            return false
        }
        sessionCookie = value.cookie
        tokens = value.tokens
        return true
    }
    private func clearPersistedSession() {
        if !host.isEmpty { Keychain.delete(account: sessionAccount) }
    }

    func connect(host: String, username: String, password: String) async throws {
        // اتصال واحد فقط في أي لحظة: الاستطلاع أثناء الدخول كان يبدأ دخولاً
        // ثانياً متزامناً فتتصادم الجلستان وتنتهي بـ125003 فوراً.
        if loginInProgress {
            await withCheckedContinuation { loginWaiters.append($0) }
            if isLoggedIn { return }
            // فشل الدخول الأصلي: نرجع نفس خطئه برمزه، لا نجاح وهمي ولا محاولة مكدّسة
            throw lastConnectError ?? RouterError.loginFailed
        }
        loginInProgress = true
        defer {
            loginInProgress = false
            let waiters = loginWaiters; loginWaiters = []
            waiters.forEach { $0.resume() }
        }
        do {
            try await performConnect(host: host, username: username, password: password)
            lastConnectError = nil; reloginTimes = []
        } catch let e as RouterError {
            isLoggedIn = false; lastConnectError = e; throw e
        } catch {
            isLoggedIn = false; lastConnectError = .notConnected; throw RouterError.notConnected
        }
    }

    private func performConnect(host: String, username: String, password: String) async throws {
        let previousHost = self.host
        let previousUser = self.username
        let previousPassword = self.password
        self.host = host.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "http://", with: "").replacingOccurrences(of: "https://", with: "")
            .components(separatedBy: "/").first ?? ""
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        self.username = user.isEmpty ? "admin" : user
        self.password = password
        guard !password.isEmpty else { throw RouterError.emptyPassword }
        if previousHost != self.host || previousUser != self.username || previousPassword != password {
            // لا نخلط جلسة جهاز/بيانات سابقة بالحالية، ولا نعيد استخدام جلسة
            // بعد تغيير كلمة المرور المدخلة.
            sessionCookie = ""; tokens = []; isLoggedIn = false
        }
        if sessionCookie.isEmpty { _ = restorePersistedSession() }
        // عقد جلسة واحد: نفس الجهاز والبيانات وجلسة حية = إعادة استخدام،
        // لا دخول جديد يطرد الجلسة الحالية أو يُرفض لقربه من السابق.
        if isLoggedIn, previousHost == self.host, previousUser == self.username, previousPassword == password {
            if let last = lastSuccessfulRequestAt, Date().timeIntervalSince(last) < 120 { return }
            if await sessionStillAlive() { persistSession(); return }
        }
        if !sessionCookie.isEmpty, await sessionStillAlive() {
            isLoggedIn = true
            if tokens.isEmpty { _ = await refreshTokensInSession() }
            persistSession()
            return
        }
        clearPersistedSession()
        // لا انتظار صامت 20 ثانية قبل كل دخول يدوي؛ إعادة الاستخدام أعلاه
        // تمنع أغلب الدخولات المتقاربة، والدخول التلقائي وحده مكبوح أدناه.
        lastLoginAttemptAt = Date()
        // محاولة دخول واحدة فقط كما في النسخة الشغالة، وبدون طلب تحقق إضافي
        // بعدها يزعج الجلسة. إثبات الدخول توقيع الخادم في SCRAM، وVM لا يعرض
        // «متصل» إلا بعد قراءة إشارة فعلية واحدة؛ إن فشلت يظهر الخطأ برمزه.
        isLoggedIn = false
        try await loginOnce()
        isLoggedIn = true
        persistSession()
    }

    /// فحص الجلسة الحالية بالكوكي نفسه دون إنشاء جلسة جديدة
    private func sessionStillAlive() async -> Bool {
        guard !sessionCookie.isEmpty,
              let xml = try? await request(path: "/api/user/state-login", timeout: 3, suppressToken: true) else { return false }
        return Self.tag("State", in: xml) == "0"
    }
    /// تجديد التوكنات داخل الجلسة الحية من webserver/token، بلا SesTokInfo
    /// الذي ينشئ جلسة ضيف جديدة ويمسح جلسة المدير.
    @discardableResult
    private func refreshTokensInSession() async -> Bool {
        guard let xml = try? await request(path: "/api/webserver/token", timeout: 4, suppressToken: true),
              let raw = Self.tag("token", in: xml), !raw.isEmpty else { return !tokens.isEmpty }
        let parts = raw.split(separator: "#").map(String.init).filter { !$0.isEmpty }
        let fresh = parts.count == 1 && parts[0].count > 32 ? [String(parts[0].suffix(32))] : parts
        tokens = fresh // استبدال لا إضافة: القديم أمام الطازج يسبب 125003
        if isLoggedIn { persistSession() }
        return !tokens.isEmpty
    }
    /// إن كان دخول يدوي جارٍ، لا يتسلل استرداد/استطلاع بين challenge
    /// وauthentication؛ ينتظر نتيجته ولا يكدّس دخولاً ثانياً فوقه.
    @discardableResult
    private func waitForLoginIfNeeded() async -> Bool {
        guard loginInProgress else { return false }
        await withCheckedContinuation { loginWaiters.append($0) }
        return true
    }
    /// استرداد هادئ: إن الجلسة حية نجدّد التوكن فقط ولا ندخل من جديد؛
    /// الدخول الكامل آخر حل ومرة واحدة.
    private func recoverSession() async throws {
        if await waitForLoginIfNeeded() {
            if isLoggedIn { return }
            throw lastConnectError ?? RouterError.sessionExpired("125003")
        }
        if await sessionStillAlive() {
            isLoggedIn = true
            _ = await refreshTokensInSession()
            return
        }
        isLoggedIn = false
        try await reloginSilently()
    }

    /// إعادة دخول صامتة عند 125003 بحد أقصى مرتين في دقيقتين مع تراجع:
    /// تكرار الدخول نفسه كان يرسل إشارات تقطع الجلسة وتقرّب قفل المحاولات.
    private func reloginSilently() async throws {
        if await waitForLoginIfNeeded() {
            if isLoggedIn { return }
            throw lastConnectError ?? RouterError.sessionExpired("125003")
        }
        // دخول واحد فقط: طلبات متوازية بعد انقطاع WAN كانت كلها تعيد الدخول
        // فتحرق سقف المحاولات وتتصادم الجلسات فيُطرد المستخدم بـ125003.
        if reloginInProgress {
            await withCheckedContinuation { reloginWaiters.append($0) }
            if isLoggedIn { return }
            throw RouterError.sessionExpired("125003")
        }
        reloginInProgress = true
        defer {
            reloginInProgress = false
            let waiters = reloginWaiters; reloginWaiters = []
            waiters.forEach { $0.resume() }
        }
        let now = Date()
        reloginTimes = reloginTimes.filter { now.timeIntervalSince($0) < 120 }
        guard reloginTimes.count < 2, !password.isEmpty, !host.isEmpty else {
            throw RouterError.sessionExpired("125003")
        }
        if let last = reloginTimes.last {
            let wait = max(0, 5 - now.timeIntervalSince(last))
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
        }
        reloginTimes.append(Date())
        try await connect(host: host, username: username, password: password)
    }

    private func loginOnce() async throws {
        isLoggedIn = false; tokens = []; sessionCookie = ""
        try await fetchSesTok()
        switch try await scramLogin() {
        case .success:
            if tokens.isEmpty { _ = await refreshTokensInSession() }
            return
        case .unsupported:
            break // إصدار قديم لا يعرف challenge_login: جرّب الطريقة القديمة
        case .authFailed(let code):
            // كلمة مرور خاطئة/قفل: لا نكدّس محاولات قديمة فوقها حتى لا يُقفل الحساب
            throw RouterError.api(code)
        }
        tokens = []; sessionCookie = ""
        try await fetchSesTok()
        if try await legacyLogin() {
            if tokens.isEmpty { _ = await refreshTokensInSession() }
            return
        }
        throw RouterError.loginFailed
    }

    private enum ScramResult { case success, unsupported, authFailed(String) }

    /// SCRAM الحديث (H155/H158): challenge_login ثم authentication_login
    /// تنبيه: هواوي ليست RFC 5802؛ في CryptoJS عندها HmacSHA256(message, key)
    /// أي المفتاح والرسالة معكوسان عن المعتاد، والصيغة القياسية تُرفض بـ108006.
    private func scramLogin() async throws -> ScramResult {
        let clientNonce = Crypto.randomNonce()
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><username>\(Self.esc(username))</username><firstnonce>\(clientNonce)</firstnonce><mode>1</mode></request>"
        let xml: String
        do {
            xml = try await request(path: "/api/user/challenge_login", method: "POST", body: body, refreshTokens: true, timeout: 5)
        } catch RouterError.api(let code) where ["100002", "404"].contains(code) {
            return .unsupported
        } catch RouterError.http(404) {
            return .unsupported
        } catch RouterError.sessionExpired(let code) {
            // 100003/125003 هنا رفض جلسة/توكن، لا غياب SCRAM؛ لا نكدّس دخولاً قديماً فوقه
            return .authFailed(code)
        }
        guard let saltHex = Self.tag("salt", in: xml),
              let serverNonce = Self.tag("servernonce", in: xml),
              let iterStr = Self.tag("iterations", in: xml), let iterations = Int(iterStr),
              iterations > 0, iterations <= 1_000_000,
              let salt = Crypto.data(fromHex: saltHex),
              let salted = Crypto.pbkdf2(password: password, salt: salt, iterations: iterations)
        else { throw RouterError.invalidResponse }
        let authMessage = "\(clientNonce),\(serverNonce),\(serverNonce)"
        // المعكوس عند هواوي: المفتاح هو النص الثابت/رسالة المصادقة، والرسالة هي المشتق
        let clientKey = Crypto.hmacSHA256(key: Data("Client Key".utf8), message: salted)
        let storedKey = Crypto.sha256(clientKey)
        let signature = Crypto.hmacSHA256(key: Data(authMessage.utf8), message: storedKey)
        let proof = Crypto.hex(Crypto.xor(clientKey, signature))
        // لا fetchSesTok هنا: جلسة جديدة تمسح حالة التحدي المرتبطة بالجلسة الحالية
        // بلا loginflag: على H155 عند فراس كسر الدخول في 1.6 و2.4 (125003
        // وطرد بعد تغيير IP)، والنسخة التي دخلت كانت بدونه. دليل جهازه أقوى.
        let body2 = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><clientproof>\(proof)</clientproof><finalnonce>\(serverNonce)</finalnonce></request>"
        let xml2: String
        do {
            xml2 = try await request(path: "/api/user/authentication_login", method: "POST", body: body2, refreshTokens: true, timeout: 5)
        } catch RouterError.api(let code) {
            return .authFailed(code)
        } catch RouterError.sessionExpired(let code) {
            return .authFailed(code)
        }
        if let serverSig = Self.tag("serversignature", in: xml2), !serverSig.isEmpty {
            let serverKey = Crypto.hmacSHA256(key: Data("Server Key".utf8), message: salted)
            let expected = Crypto.hex(Crypto.hmacSHA256(key: Data(authMessage.utf8), message: serverKey))
            guard serverSig.lowercased() == expected else { return .authFailed("108006") }
            return .success
        }
        // رد بلا رمز خطأ (request ترمي عند أي <error>) هو قبول الراوتر كما في
        // النسخة الشغالة؛ التشدد هنا في 1.6 كان جزءاً من منع الدخول.
        return .success
    }

    /// الطريقة القديمة password_type=4 بصيغتها المعروفة فقط، محاولة واحدة
    /// (تكديس صيغ خاطئة كان يقرّب قفل المحاولات، والحساب بتوكن قديم كان يفشل دائماً)
    private func legacyLogin() async throws -> Bool {
        let shaB64 = Data(Crypto.sha256Hex(password).utf8).base64EncodedString()
        let candidate = Data(Crypto.sha256Hex(username + shaB64 + (tokens.first ?? "")).utf8).base64EncodedString()
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Username>\(Self.esc(username))</Username><Password>\(candidate)</Password><password_type>4</password_type></request>"
        let xml = try await request(path: "/api/user/login", method: "POST", body: body, refreshTokens: true, timeout: 5)
        return xml.contains("<response>OK</response>")
    }

    func disconnect() async {
        _ = try? await request(path: "/api/user/logout", method: "POST",
                                body: "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Logout>1</Logout></request>")
        isLoggedIn = false; tokens = []; sessionCookie = ""; password = ""
        lastSuccessfulRequestAt = nil
        clearPersistedSession()
    }

    private func ensureSession() async throws {
        // لا طلبات أثناء الدخول: طلب بين challenge وauthentication يستهلك
        // توكناً من القائمة ويكسر حالة التحدي المرتبطة بالجلسة.
        if await waitForLoginIfNeeded(), !isLoggedIn {
            // الدخول الذي انتظرناه فشل؛ لا نبدأ دخولاً ثانياً فوراً فوقه.
            throw lastConnectError ?? RouterError.sessionExpired("125003")
        }
        if !isLoggedIn { try await reloginSilently() }
    }
    func get(_ path: String) async throws -> String {
        try await ensureSession()
        do { return try await request(path: path) }
        catch RouterError.sessionExpired(_) {
            if await waitForLoginIfNeeded() {
                guard isLoggedIn else { throw lastConnectError ?? RouterError.sessionExpired("125003") }
                return try await request(path: path)
            }
            try await recoverSession()
            return try await request(path: path)
        }
    }
    func post(_ path: String, _ body: String, contentType: String = "application/xml") async throws -> String {
        try await ensureSession()
        // لا SesTokInfo بعد الدخول أبداً: ينشئ جلسة جديدة ويمسح جلسة المدير.
        // إن فرغت قائمة التوكنات نعيد الدخول كما في الأندرويد.
        if tokens.isEmpty {
            // لا دخول جديد لمجرد فراغ التوكن: جدّده داخل الجلسة الحية أولاً
            if !(await refreshTokensInSession()) { try await recoverSession() }
        }
        do { return try await request(path: path, method: "POST", body: body, contentType: contentType) }
        catch RouterError.sessionExpired(_) {
            if await waitForLoginIfNeeded() {
                guard isLoggedIn else { throw lastConnectError ?? RouterError.sessionExpired("125003") }
                return try await request(path: path, method: "POST", body: body, contentType: contentType)
            }
            try await recoverSession()
            return try await request(path: path, method: "POST", body: body, contentType: contentType)
        }
    }

    // MARK: - القراءة
    /// مكوّن واحد من نص band المركّب، مثل: 20MHz@1450(B3)
    private struct Carrier { var bw: String; var earfcn: String; var band: String; var isNR: Bool }
    private static func parseCarriers(_ raw: String) -> [Carrier] {
        // الصيغة الفعلية في H155: 20MHz@1450(B3) + 20MHz@500(B1) + 100MHz@656640(N77) + 100MHz@640776(N77)
        guard let re = try? NSRegularExpression(
            pattern: #"([0-9]+(?:\.[0-9]+)?)\s*MHz\s*@\s*([0-9]+)\s*\(\s*([BN][0-9]+)\s*\)"#,
            options: [.caseInsensitive]) else { return [] }
        let ns = raw as NSString
        return re.matches(in: raw, range: NSRange(location: 0, length: ns.length)).map { m in
            let band = ns.substring(with: m.range(at: 3)).uppercased()
            return Carrier(bw: ns.substring(with: m.range(at: 1)),
                           earfcn: ns.substring(with: m.range(at: 2)),
                           band: band, isNR: band.hasPrefix("N"))
        }
    }
    private static func dlEarfcn(_ raw: String) -> String {
        // earfcn يأتي أحياناً: DL:1450 UL:19450 — الأصلي يعرض DL فقط
        if let r = raw.range(of: #"DL:\s*([0-9]+)"#, options: .regularExpression) {
            return raw[r].filter(\.isNumber)
        }
        return raw.filter(\.isNumber)
    }
    private static func shortBand(_ raw: String) -> String {
        if let c = parseCarriers(raw).first { return c.band }
        let up = raw.uppercased()
        return up.count <= 4 ? up : ""
    }

    func signal() async throws -> SignalInfo {
        let xml = try await get("/api/device/signal")
        var s = SignalInfo()
        s.rsrp = num("rsrp", in: xml); s.rsrq = num("rsrq", in: xml)
        s.sinr = num("sinr", in: xml); s.rssi = num("rssi", in: xml)
        s.nrRsrp = num("nrrsrp", in: xml); s.nrRsrq = num("nrrsrq", in: xml); s.nrSinr = num("nrsinr", in: xml)
        s.nrRssi = num("nrrssi", in: xml)
        s.pci = Self.tag("pci", in: xml) ?? ""
        s.earfcn = Self.dlEarfcn(Self.tag("dl_earfcn", in: xml) ?? Self.tag("earfcn", in: xml) ?? "")
        s.nrPci = Self.tag("nrpci", in: xml) ?? Self.tag("nr_pci", in: xml) ?? ""
        s.nrEarfcn = Self.dlEarfcn(Self.tag("nrearfcn", in: xml) ?? Self.tag("nr_dl_earfcn", in: xml)
                                   ?? Self.tag("nrarfcn", in: xml) ?? "")
        s.lteBw = Self.tag("lbandwidth", in: xml) ?? Self.tag("lte_bandwidth", in: xml)
            ?? Self.tag("dlbandwidth", in: xml) ?? Self.tag("bandwidth", in: xml) ?? ""
        s.nrBw = Self.tag("nrbandwidth", in: xml) ?? Self.tag("nr5g_bandwidth", in: xml)
            ?? Self.tag("nr_dlbandwidth", in: xml) ?? ""
        s.cellId = Self.tag("cell_id", in: xml) ?? ""
        s.secRsrp = num("secrsrp", in: xml) ?? num("seccellrsrp", in: xml)
        s.secRsrq = num("secrsrq", in: xml); s.secSinr = num("secsinr", in: xml)
        s.secRssi = num("secrssi", in: xml)
        s.nrSecRsrp = num("nrsecrsrp", in: xml) ?? num("nrsccrsrp", in: xml)
        s.nrSecRsrq = num("nrsecrsrq", in: xml); s.nrSecSinr = num("nrsecsinr", in: xml)
        s.nrSecRssi = num("nrsecrssi", in: xml)

        // الأساسي/الثانوي لكل 4G و5G من نص band المركّب نفسه
        let rawBand = Self.tag("band", in: xml) ?? ""
        let carriers = Self.parseCarriers(rawBand)
        let lte = carriers.filter { !$0.isNR }
        let nr = carriers.filter { $0.isNR }
        if let primary = lte.first(where: { $0.earfcn == s.earfcn }) ?? lte.first {
            s.band = primary.band; s.earfcn = primary.earfcn; s.lteBw = primary.bw
            if let sec = lte.first(where: { $0.earfcn != primary.earfcn }) {
                s.secBand = sec.band; s.secEarfcn = sec.earfcn; s.secBw = sec.bw
            }
        } else {
            // لا مكوّنات: band قد يكون B3 وحده
            s.band = rawBand.uppercased().hasPrefix("B") && rawBand.count <= 4 ? rawBand.uppercased() : ""
        }
        if let primary = nr.first(where: { $0.earfcn == s.nrEarfcn }) ?? nr.first {
            s.nrBand = primary.band; s.nrEarfcn = primary.earfcn; s.nrBw = primary.bw
            if let sec = nr.first(where: { $0.earfcn != primary.earfcn }) {
                s.nrSecBand = sec.band; s.nrSecEarfcn = sec.earfcn; s.nrSecBw = sec.bw
            }
        } else if let nb = Self.tag("nrband", in: xml), nb.count <= 4 {
            s.nrBand = nb.uppercased()
        }
        s.lteBw = s.lteBw.filter { $0.isNumber || $0 == "." }
        s.nrBw = s.nrBw.filter { $0.isNumber || $0 == "." }
        s.networkType = (s.nrRsrp != nil || !s.nrBand.isEmpty) ? "5G" : "4G"

        // بلا طلب seccellinfo ثانٍ مع كل إشارة: طلب واحد هادي فقط،
        // وPCI الثانوي يُقرأ من شاشة الخلايا عند فتحها.
        return s
    }
    func deviceInfo() async throws -> DeviceInfo {
        let xml = try await get("/api/device/information")
        var d = DeviceInfo()
        d.deviceName = Self.tag("DeviceName", in: xml) ?? ""
        d.serial = Self.tag("SerialNumber", in: xml) ?? ""
        d.imei = Self.tag("Imei", in: xml) ?? ""
        d.imsi = Self.tag("Imsi", in: xml) ?? ""
        d.hardwareVersion = Self.tag("HardwareVersion", in: xml) ?? ""
        d.softwareVersion = Self.tag("SoftwareVersion", in: xml) ?? ""
        d.wanIP = Self.tag("WanIPAddress", in: xml) ?? ""
        d.macAddress = Self.tag("MacAddress1", in: xml) ?? ""
        d.uptime = Self.tag("uptime", in: xml) ?? ""
        d.wanIPv6 = Self.tag("WanIPv6Address", in: xml) ?? Self.tag("IPv6WanIPAddress", in: xml) ?? ""
        d.simStatus = Self.tag("SimStatus", in: xml) ?? ""
        if let plmn = try? await get("/api/net/current-plmn") { // طلب واحد إضافي فقط للمشغّل
            if d.wanIP.isEmpty { d.wanIP = Self.tag("WanIPAddress", in: plmn) ?? "" }
            d.operatorName = Self.tag("FullName", in: plmn) ?? Self.tag("ShortName", in: plmn)
                ?? Self.tag("OperatorName", in: plmn) ?? ""
            d.plmn = Self.tag("Numeric", in: plmn) ?? Self.tag("PLMN", in: plmn)
                ?? Self.tag("Plmn", in: plmn) ?? ""
        }
        return d
    }
    func traffic() async throws -> TrafficInfo {
        let xml = try await get("/api/monitoring/traffic-statistics")
        var t = TrafficInfo()
        t.downloadRate = num("CurrentDownloadRate", in: xml) ?? 0
        t.uploadRate = num("CurrentUploadRate", in: xml) ?? 0
        t.totalDownload = num("TotalDownload", in: xml) ?? 0
        t.totalUpload = num("TotalUpload", in: xml) ?? 0
        t.connectTime = Int(num("CurrentConnectTime", in: xml) ?? 0)
        return t
    }
    /// قائمة خلايا هواوي الحديث: نص واحد، سجلات مفصولة بـ؛ وحقول بـ،
    /// مجاورة 7 حقول: earfcn,band,pci,rsrp,rsrq,rssi,sinr
    /// ثانوية 8 حقول: earfcn,band,bandwidth,pci,rsrp,rsrq,rssi,sinr
    /// (لا توجد كتل <cell>؛ البحث عنها كان يرجّع قائمة فارغة دائماً)
    private static func parseCellList(_ raw: String?, isNR: Bool, secondary: Bool) -> [CellInfo] {
        guard let raw, !raw.isEmpty else { return [] }
        func value(_ s: String) -> Double? {
            let t = s.trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: "dBm", with: "").replacingOccurrences(of: "dB", with: "")
                .trimmingCharacters(in: .whitespaces)
            return (t.isEmpty || t == "--") ? nil : Double(t)
        }
        func bandName(_ s: String) -> String {
            let t = s.trimmingCharacters(in: .whitespaces).uppercased()
            if t.isEmpty || t == "--" { return "" }
            if let c = parseCarriers(t).first { return c.band }
            if t.allSatisfy(\.isNumber) { return (isNR ? "N" : "B") + t }
            return t.count <= 4 ? t : shortBand(t)
        }
        return raw.split(separator: ";").compactMap { record in
            let f = record.split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard f.count >= 7 else { return nil }
            let hasBw = f.count >= 8
            let base = hasBw ? 3 : 2   // موضع pci
            let pci = f[base] == "--" ? "" : f[base]
            let earfcn = dlEarfcn(f[0])
            guard !pci.isEmpty || !earfcn.isEmpty else { return nil }
            return CellInfo(pci: pci, earfcn: earfcn, band: bandName(f[1]),
                            rsrp: value(f[base + 1]), rsrq: value(f[base + 2]),
                            sinr: value(f[base + 4]), rssi: value(f[base + 3]),
                            bw: hasBw ? f[2].filter { $0.isNumber || $0 == "." } : "",
                            type: isNR ? "5G" : "4G",
                            isPrimary: false, isSecondary: secondary)
        }
    }
    /// قراءة اختيارية: رفض المسار بـ100003 على الحديث لا يعني موت الجلسة،
    /// فلا نعيد الدخول ولا نطرد المستخدم بسبب شاشة الخلايا.
    private func getOptional(_ path: String) async -> String? {
        try? await ensureSession()
        do { return try await request(path: path) }
        catch RouterError.sessionExpired(let code) where code == "100003" {
            isLoggedIn = true   // الجلسة حية؛ المسار وحده مرفوض على هذا الإصدار
            return nil
        } catch { return nil }
    }
    func neighborCells() async throws -> [CellInfo] {
        var cells: [CellInfo] = []
        if let xml = await getOptional("/api/device/nbrcellinfo") {
            cells += Self.parseCellList(Self.tag("nbrcell_ltelist", in: xml), isNR: false, secondary: false)
            cells += Self.parseCellList(Self.tag("nbrcell_nrlist", in: xml), isNR: true, secondary: false)
        }
        if let xml = await getOptional("/api/device/seccellinfo") {
            let secs = Self.parseCellList(Self.tag("lteseccell_list", in: xml), isNR: false, secondary: true)
                + Self.parseCellList(Self.tag("nrseccell_list", in: xml), isNR: true, secondary: true)
            for sec in secs {
                // قائمة المجاورة تشمل خلية الثانوي نفسها: علّمها بدل تكرارها
                if let i = cells.firstIndex(where: { $0.pci == sec.pci && $0.earfcn == sec.earfcn && $0.type == sec.type }) {
                    cells[i].isSecondary = true
                    if cells[i].bw.isEmpty { cells[i].bw = sec.bw }
                    if cells[i].sinr == nil { cells[i].sinr = sec.sinr }
                } else { cells.append(sec) }
            }
        }
        if cells.isEmpty {
            // إن رفض الإصدار المسارين: اعرض خلايا الخدمة الحقيقية من الإشارة
            // (أساسي/ثانوي 4G و5G) بدل جدول فارغ.
            let s = try await signal()
            if !s.pci.isEmpty || !s.earfcn.isEmpty {
                cells.append(CellInfo(pci: s.pci, earfcn: s.earfcn, band: s.band, rsrp: s.rsrp,
                                      rsrq: s.rsrq, sinr: s.sinr, rssi: s.rssi, bw: s.lteBw,
                                      type: "4G", isPrimary: true))
            }
            if !s.secEarfcn.isEmpty {
                cells.append(CellInfo(pci: s.secPci, earfcn: s.secEarfcn, band: s.secBand, rsrp: s.secRsrp,
                                      rsrq: s.secRsrq, sinr: s.secSinr, rssi: s.secRssi, bw: s.secBw,
                                      type: "4G", isSecondary: true))
            }
            if !s.nrPci.isEmpty || !s.nrEarfcn.isEmpty {
                cells.append(CellInfo(pci: s.nrPci, earfcn: s.nrEarfcn, band: s.nrBand, rsrp: s.nrRsrp,
                                      rsrq: s.nrRsrq, sinr: s.nrSinr, rssi: s.nrRssi, bw: s.nrBw,
                                      type: "5G", isPrimary: true))
            }
            if !s.nrSecEarfcn.isEmpty {
                cells.append(CellInfo(pci: s.nrSecPci, earfcn: s.nrSecEarfcn, band: s.nrSecBand, rsrp: s.nrSecRsrp,
                                      rsrq: s.nrSecRsrq, sinr: s.nrSecSinr, rssi: s.nrSecRssi, bw: s.nrSecBw,
                                      type: "5G", isSecondary: true))
            }
        }
        return cells.sorted { ($0.rsrp ?? -999) > ($1.rsrp ?? -999) }
    }
    func connectedHosts() async throws -> [ConnectedHost] {
        var hosts: [ConnectedHost] = []
        // HostInfo هو مسار الأصلي ويفرّق سلكي/لاسلكي إن كشفه الإصدار
        if let xml = try? await get("/api/system/HostInfo") {
            for b in Self.blocks("Host", in: xml) {
                let iface = (Self.tag("InterfaceType", in: b) ?? Self.tag("ConnectType", in: b) ?? "").lowercased()
                hosts.append(ConnectedHost(name: Self.tag("HostName", in: b) ?? Self.tag("Name", in: b) ?? "جهاز",
                                           ip: Self.tag("IpAddress", in: b) ?? Self.tag("IPAddress", in: b) ?? "",
                                           mac: Self.tag("MacAddress", in: b) ?? "",
                                           isActive: (Self.tag("Active", in: b) ?? "1") == "1",
                                           isWired: iface.contains("lan") || iface.contains("eth") || iface == "1"))
            }
        }
        if hosts.isEmpty, let xml = try? await get("/api/wlan/host-list") {
            for b in Self.blocks("Host", in: xml) {
                hosts.append(ConnectedHost(name: Self.tag("HostName", in: b) ?? "جهاز",
                                           ip: Self.tag("IpAddress", in: b) ?? "",
                                           mac: Self.tag("MacAddress", in: b) ?? "",
                                           isActive: (Self.tag("Active", in: b) ?? "1") == "1"))
            }
        }
        if hosts.isEmpty, let xml = try? await get("/api/lan/host-info") {
            for b in Self.blocks("Host", in: xml) {
                hosts.append(ConnectedHost(name: Self.tag("HostName", in: b) ?? "جهاز",
                                           ip: Self.tag("IpAddress", in: b) ?? "",
                                           mac: Self.tag("MacAddress", in: b) ?? "", isWired: true))
            }
        }
        return hosts
    }
    func renameHost(mac: String, name: String) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><MacAddress>\(Self.esc(mac))</MacAddress><HostName>\(Self.esc(name))</HostName></request>"
        _ = try await post("/api/lan/changedevicename", body)
    }

    // MARK: - APN / IP / DNS
    func apnProfiles() async throws -> [APNProfile] {
        let xml = try await get("/api/dialup/profiles")
        let defaultIndex = Self.tag("CurrentProfile", in: xml) ?? ""
        return Self.blocks("Profile", in: xml).map { b in
            let idx = Self.tag("Index", in: b) ?? UUID().uuidString
            return APNProfile(id: idx, name: Self.tag("Name", in: b) ?? "APN",
                              apn: Self.tag("ApnName", in: b) ?? "",
                              username: Self.tag("Username", in: b) ?? "",
                              isDefault: idx == defaultIndex || (Self.tag("IsDefault", in: b) ?? "") == "1")
        }
    }
    func setDefaultAPN(index: String) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><SetDefault>\(index)</SetDefault></request>"
        _ = try await post("/api/dialup/profiles", body)
        // تحقق فعلي: الافتراضي صار هو المطلوب، وإلا فالأمر لم يُنفذ
        let profiles = try await apnProfiles()
        guard profiles.first(where: { $0.isDefault })?.id == index else {
            throw RouterError.api("APN")
        }
    }
    func setMobileData(_ on: Bool) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><dataswitch>\(on ? 1 : 0)</dataswitch></request>"
        _ = try await post("/api/dialup/mobile-dataswitch", body)
    }
    func mobileDataOn() async -> Bool? {
        guard let xml = try? await get("/api/dialup/mobile-dataswitch"),
              let v = Self.tag("dataswitch", in: xml) else { return nil }
        return v == "1"
    }
    private func sleepSec(_ s: Int) async {
        try? await Task.sleep(nanoseconds: UInt64(s) * 1_000_000_000)
    }
    /// انتظار حالة مفتاح البيانات فعلياً كما يقرأها المودم، لا كما طلبناها
    private func waitSwitch(_ on: Bool, seconds: Int) async -> Bool {
        var elapsed = 0
        while elapsed <= seconds {
            if await mobileDataOn() == on { return true }
            if elapsed == seconds { break }
            await sleepSec(2); elapsed += 2
        }
        return false
    }
    /// إطفاء/تشغيل البيانات مع تحقق بإعادة القراءة وإعادة الطلب مرة.
    /// قبل 3.8 كنا نطلب الإطفاء ولا نتحقق: إن بقي المفتاح 1 لم تنفك جلسة
    /// PDP أصلاً ورجع نفس IP (ظهر مع شريحة موبايلي على المودم الجديد).
    private func setMobileDataVerified(_ on: Bool) async throws {
        for _ in 0..<2 {
            try await setMobileData(on)
            if await waitSwitch(on, seconds: 10) { return }
        }
        throw RouterError.api(on ? "DATA" : "DATAOFF")
    }
    /// إعادة تشغيل البيانات مضمونة المحاولة: لا نترك المودم مطفياً أبداً
    private func ensureMobileDataOn() async throws {
        if await mobileDataOn() == true { return }
        try await setMobileDataVerified(true)
    }
    /// قراءة WAN خفيفة: طلب واحد فقط (deviceInfo ثلاثة طلبات، وتكرارها كل
    /// 3 ثوانٍ أثناء إعادة الاتصال كان يجهد الجلسة ويستفز 125003)
    private func wanIPOnly() async -> String {
        guard let xml = try? await get("/api/device/information") else { return "" }
        let ip = Self.tag("WanIPAddress", in: xml) ?? ""
        return ip == "0.0.0.0" ? "" : ip
    }
    /// IP العام الحقيقي كما يراه الإنترنت (WAN المودم قد يكون CGNAT خاصاً
    /// يتغير تغيراً بسيطاً؛ فراس لاحظ ذلك). الجوال على واي فاي المودم فهذا
    /// عنوان خروج المودم نفسه.
    private func publicIP() async -> String {
        guard let url = URL(string: "https://api.ipify.org") else { return "" }
        var req = URLRequest(url: url); req.timeoutInterval = 8
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let ip = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              ip.split(separator: ".").count == 4 else { return "" }
        return ip
    }
    /// انتظار اختفاء WAN بعد الإطفاء: دليل أن جلسة PDP انفكت فعلاً،
    /// وبدونه يعيد المشغّل (موبايلي خصوصاً) نفس العنوان اللاصق.
    private func waitWANCleared(seconds: Int) async -> Bool {
        var elapsed = 0
        while elapsed <= seconds {
            if await wanIPOnly().isEmpty { return true }
            if elapsed == seconds { break }
            await sleepSec(3); elapsed += 3
        }
        return false
    }
    private func waitForIP(old: String, seconds: Int,
                           progress: (@Sendable (String) -> Void)? = nil) async -> String {
        var last = ""
        var elapsed = 0
        while elapsed < seconds {
            await sleepSec(5)
            elapsed += 5
            let ip = await wanIPOnly()
            if !ip.isEmpty {
                last = ip
                if !old.isEmpty, last != old { return last }
                if old.isEmpty { return last }
                progress?("رجع الاتصال بنفس IP، أنتظر اكتمال التسجيل…")
            } else {
                progress?("بانتظار تسجيل المودم بالشبكة…")
            }
        }
        return last
    }
    /// بعد إعادة اتصال WAN قد يبطل الراوتر جلسة المدير؛ نثبت الجلسة بقراءة
    /// واحدة، وإن ماتت نعيد الدخول مرة واحدة هنا حتى لا يُطرد المستخدم.
    private func ensureAliveAfterReconnect() async {
        if (try? await signal()) != nil { return }
        isLoggedIn = false
        try? await reloginSilently()
    }
    /// دورة فصل/وصل كاملة بآلية الأندرويد (mobile-dataswitch) لكن بتحقق
    /// قبل/بعد: المفتاح يصير 0 فعلاً، WAN يختفي، إطفاء لا يقل عن offSeconds
    /// (10 ثوانٍ كانت قصيرة لعنوان موبايلي اللاصق)، ثم تشغيل مُتحقق وانتظار IP.
    private func dataCycle(offSeconds: Int, oldIP: String,
                           progress: (@Sendable (String) -> Void)?) async throws -> String {
        progress?("أفصل بيانات المودم وأتحقق من الفصل…")
        try await setMobileDataVerified(false)
        let cleared = await waitWANCleared(seconds: 21)
        progress?(cleared ? "انفك الاتصال، أنتظر قبل الوصل…"
                          : "لسا IP ظاهر، أكمل الانتظار لفك الجلسة…")
        await sleepSec(offSeconds)
        progress?("أشغّل البيانات وأنتظر IP جديداً…")
        try await ensureMobileDataOn()
        let ip = await waitForIP(old: oldIP, seconds: 60, progress: progress)
        await ensureAliveAfterReconnect()
        return ip
    }
    /// تغيير IP بآلية الأندرويد المفكوك (بكودنا): إعادة اتصال البيانات
    /// (mobile-dataswitch) ثم تبديل ملف APN الافتراضي (SetDefault) والرجوع
    /// للأصلي، مع تحقق قبل/بعد من WAN والعام معاً. الجديد في 3.8 لموبايلي:
    /// إطفاء مُتحقق منه وانتظار اختفاء WAN وإطفاء أطول، وبديل APN يعمل حتى
    /// لو المودم فيه ملف واحد (نسخة مؤقتة بنفس APN تُحذف بعد الرجوع)،
    /// والنجاح إذا تغيّر WAN أو العام (CGNAT قد يثبّت أحدهما ويبدّل الآخر).
    func changeIP(progress: (@Sendable (String) -> Void)? = nil) async throws -> IPChangeResult {
        progress?("أقرأ IP المودم الحالي…")
        var oldIP = await wanIPOnly()
        if oldIP.isEmpty { await sleepSec(3); oldIP = await wanIPOnly() }
        let oldPublic = await publicIP()
        let profiles = (try? await apnProfiles()) ?? []
        let original = profiles.first(where: { $0.isDefault })

        func result(_ ip: String, _ attempts: Int, _ method: String) async -> IPChangeResult {
            let pub = await publicIP()
            let changed = (!oldIP.isEmpty && !ip.isEmpty && ip != oldIP)
                || (!oldPublic.isEmpty && !pub.isEmpty && pub != oldPublic)
            return IPChangeResult(old: oldIP, new: ip, changed: changed,
                                  attempts: attempts, method: method,
                                  publicOld: oldPublic, publicNew: pub)
        }

        // المحاولة 1: فصل/وصل مُتحقق، إطفاء 20 ثانية على الأقل
        var ip = ""
        do {
            ip = try await dataCycle(offSeconds: 20, oldIP: oldIP, progress: progress)
        } catch let e as RouterError {
            // لا نترك البيانات مطفية مهما صار، ثم نكمل لبديل APN إن أمكن
            try? await ensureMobileDataOn()
            await ensureAliveAfterReconnect()
            if original == nil { throw e }
        }
        if !ip.isEmpty {
            let r = await result(ip, 1, "إعادة اتصال البيانات")
            if r.changed { return r }
        }

        // المحاولة 2: تبديل APN الافتراضي والرجوع، مع دورة فصل عند كل تبديل
        // حتى تنفك جلسة PDP فعلاً لا أن يبقى الاتصال على الملف السابق.
        guard let original else {
            if ip.isEmpty { throw RouterError.api("IP") }
            return await result(ip, 1, "إعادة اتصال البيانات")
        }
        var other = profiles.first(where: { !$0.isDefault })
        var tempID: String? = nil
        if other == nil, !original.apn.isEmpty {
            // مودم بملف واحد (حال موبايلي الجديد): نسخة مؤقتة بنفس APN
            progress?("ملف APN واحد، أنشئ نسخة مؤقتة للتبديل…")
            do {
                try await createAPN(name: "IP-Temp", apn: original.apn, makeDefault: false)
                let now = (try? await apnProfiles()) ?? []
                other = now.first(where: { $0.name == "IP-Temp" && !$0.isDefault })
                tempID = other?.id
            } catch { other = nil }
        }
        guard let other else {
            // لا بديل APN: محاولة فصل أطول أخيرة بدل الاستسلام بنفس IP
            progress?("نفس IP، أجرّب فصلاً أطول…")
            let ip2 = try await dataCycle(offSeconds: 45, oldIP: oldIP, progress: progress)
            if ip2.isEmpty { throw RouterError.api("IP") }
            return await result(ip2, 2, "فصل أطول للبيانات")
        }
        progress?("نفس IP، أبدّل APN وأرجع للأصلي…")
        do {
            try await setDefaultAPN(index: other.id)
            _ = try? await dataCycle(offSeconds: 15, oldIP: oldIP, progress: progress)
        } catch { }
        do {
            try await setDefaultAPN(index: original.id)
        } catch {
            await ensureAliveAfterReconnect()
            throw RouterError.api("APNRESTORE")
        }
        progress?("رجع APN الأصلي، أفصل وأوصل لIP النهائي…")
        ip = (try? await dataCycle(offSeconds: 15, oldIP: oldIP, progress: progress)) ?? ""
        if ip.isEmpty { ip = await wanIPOnly() }
        await ensureAliveAfterReconnect()
        if let tempID { try? await deleteAPN(id: tempID) }
        if ip.isEmpty { throw RouterError.api("IP") }
        return await result(ip, 2, "تبديل APN والرجوع")
    }
    // MARK: - DNS عبر WAN (cradle) كما في الأندرويد المفكوك
    // الآلية الأصلية لا تكتب /api/dhcp/settings أصلاً (لهذا بقي DNS عند
    // 192.168.8.1 عندنا): تقرأ وتكتب /api/cradle/basic-info، وتنسخ حقول
    // WAN كما هي حرفياً (ipaddress هنا عنوان WAN ويُنسخ دون تغيير؛
    // IP الجهاز المحلي 192.168.8.1 لا يظهر ولا يُلمس)، وتغيّر فقط
    // dynamicsetdnsmanual/dynamicprimarydns/dynamicsecondarydns.
    private func cradleDNS() async throws -> DNSState {
        let xml = try await get("/api/cradle/basic-info")
        guard let mode = Self.tag("dynamicsetdnsmanual", in: xml),
              mode == "0" || mode == "1" else { throw RouterError.api("DNS") }
        let p = Self.tag("dynamicprimarydns", in: xml) ?? ""
        let s = Self.tag("dynamicsecondarydns", in: xml) ?? ""
        return DNSState(manual: mode == "1",
                        primary: p == "0.0.0.0" ? "" : p,
                        secondary: s == "0.0.0.0" ? "" : s)
    }
    func dnsSettings() async throws -> (primary: String, secondary: String) {
        if let d = try? await cradleDNS(), !d.primary.isEmpty {
            return (d.primary, d.secondary)
        }
        // احتياط قراءة فقط للطرازات التي لا تكشف cradle: قيم DHCP الحية
        let xml = try await get("/api/dhcp/settings")
        let manual = (Self.tag("DnsStatus", in: xml) ?? "0") == "1"
        if manual {
            return (Self.tag("PrimaryDns", in: xml) ?? "",
                    Self.tag("SecondaryDns", in: xml) ?? "")
        }
        return (Self.tag("dynamicprimarydns", in: xml) ?? Self.tag("PrimaryDns", in: xml) ?? "",
                Self.tag("dynamicsecondarydns", in: xml) ?? Self.tag("SecondaryDns", in: xml) ?? "")
    }
    /// حالة DNS مع التمييز بين التلقائي واليدوي، لحفظ الأصل والرجوع له بدقة
    func dnsState() async throws -> DNSState {
        if let d = try? await cradleDNS() { return d }
        let xml = try await get("/api/dhcp/settings")
        let manual = (Self.tag("DnsStatus", in: xml) ?? "0") == "1"
        return DNSState(manual: manual,
                        primary: Self.tag("PrimaryDns", in: xml) ?? "",
                        secondary: Self.tag("SecondaryDns", in: xml) ?? "")
    }
    /// كتابة DNS بآلية الأندرويد المفكوك نفسها (بكودنا): POST إلى
    /// /api/cradle/basic-info بجسم ينسخ حقول WAN الأربعة عشر كما قرأها
    /// الجهاز، مضافاً dialmode=0 وmaxidletime=600 وحقول IPv6 إن وُجدت،
    /// ولا يتغير إلا dynamicsetdnsmanual وقيمتا DNS الديناميكيتان
    /// (0.0.0.0 عند التلقائي). ثم انتظار 2.5 ثانية وإعادة قراءة حتى
    /// 5 محاولات بفاصل ثانيتين قبل إعلان النجاح أو الفشل.
    @discardableResult
    func setDNS(primary: String, secondary: String) async throws -> (primary: String, secondary: String) {
        let manual = !primary.isEmpty
        let dns1 = manual ? primary : "0.0.0.0"
        let dns2 = (manual && !secondary.isEmpty) ? secondary : "0.0.0.0"
        let xml = try await get("/api/cradle/basic-info")
        guard let connectionMode = Self.tag("connectionmode", in: xml),
              !connectionMode.isEmpty else { throw RouterError.api("DNS") }
        // connectionmode=7 يعني Multi-WAN وله مسار DNS منفصل في الأصلي
        guard connectionMode != "7" else { throw RouterError.api("DNS") }
        for required in ["pppoemtu", "dynamicipmtu", "staticipmtu", "dynamicsetdnsmanual"] {
            guard Self.tag(required, in: xml) != nil else { throw RouterError.api("DNS") }
        }
        func esc(_ v: String) -> String {
            v.replacingOccurrences(of: "&", with: "&amp;")
             .replacingOccurrences(of: "<", with: "&lt;")
             .replacingOccurrences(of: ">", with: "&gt;")
        }
        var inner = ""
        for field in ["connectionmode", "pppoeuser", "pppoeservname", "pppoemtu",
                      "dynamicipmtu", "ipaddress", "netmask", "gateway",
                      "primarydns", "secondarydns", "staticipmtu",
                      "dynamicsetdnsmanual", "dynamicprimarydns", "dynamicsecondarydns"] {
            var value = Self.tag(field, in: xml) ?? ""
            if field == "dynamicsetdnsmanual" { value = manual ? "1" : "0" }
            if field == "dynamicprimarydns" { value = dns1 }
            if field == "dynamicsecondarydns" { value = dns2 }
            inner += "<\(field)>\(esc(value))</\(field)>"
        }
        inner += "<dialmode>0</dialmode><maxidletime>600</maxidletime>"
        for field in ["ipv6enable", "ipv6address", "ipv6prefixlength",
                      "ipv6gateway", "ipv6primarydns", "ipv6secondarydns"] {
            if let value = Self.tag(field, in: xml) {
                inner += "<\(field)>\(esc(value))</\(field)>"
            }
        }
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request>\(inner)</request>"
        _ = try await post("/api/cradle/basic-info", body)
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        for attempt in 0..<5 {
            if attempt > 0 { try? await Task.sleep(nanoseconds: 2_000_000_000) }
            guard let now = try? await cradleDNS() else { continue }
            let pOK = manual ? now.primary == dns1 : !now.manual
            let sOK = dns2 == "0.0.0.0" || now.secondary == dns2 || now.secondary.isEmpty
            if now.manual == manual && pOK && sOK {
                if manual { return (dns1, dns2 == "0.0.0.0" ? "" : dns2) }
                return await dnsSettingsOrEmpty()
            }
        }
        throw RouterError.api("DNS")
    }
    private func dnsSettingsOrEmpty() async -> (primary: String, secondary: String) {
        (try? await dnsSettings()) ?? ("", "")
    }
    // MARK: - النطاقات والخلية والأوضاع
    private func netModeXML() async throws -> String { try await get("/api/net/net-mode") }
    private func netModeBody(mode: String, networkBand: String, lte: String, nr: String) -> String {
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><NetworkMode>\(mode)</NetworkMode><NetworkBand>\(networkBand)</NetworkBand><LTEBand>\(lte)</LTEBand><NRBand>\(nr)</NRBand></request>"
    }
    /// النطاقات الحالية والمختارة فعلياً على المودم
    func currentBands() async throws -> (lte: Set<BandOption>, nr: Set<BandOption>, mode: String) {
        let xml = try await netModeXML()
        return (Bands.decodeMask(Self.tag("LTEBand", in: xml) ?? "", options: Bands.lte),
                Bands.decodeMask(Self.tag("NRBand", in: xml) ?? "", options: Bands.nr),
                Self.tag("NetworkMode", in: xml) ?? "00")
    }
    /// النطاقات المدعومة من الجهاز نفسه (net-mode-list) إن كشفها الإصدار
    func supportedBands() async -> (lte: Set<BandOption>, nr: Set<BandOption>)? {
        guard let xml = try? await get("/api/net/net-mode-list") else { return nil }
        let lte = Bands.decodeMask(Self.tag("LTEBand", in: xml) ?? "", options: Bands.lte)
        let nr = Bands.decodeMask(Self.tag("NRBand", in: xml) ?? "", options: Bands.nr)
        return (lte.isEmpty && nr.isEmpty) ? nil : (lte, nr)
    }
    func setBands(lte: Set<BandOption>, nr: Set<BandOption>, mode: NetworkMode) async throws {
        let lteMask = lte.isEmpty ? "7FFFFFFFFFFFFFFF" : Bands.mask(lte)
        let nrMask = nr.isEmpty ? "3FFFFFFFFFFFFFFF" : Bands.mask(nr)
        // نحفظ السابق للتراجع، ونحافظ على وضع الشبكة الحالي بدل تصفيره
        let before = try? await netModeXML()
        let keepMode = before.flatMap { Self.tag("NetworkMode", in: $0) } ?? mode.rawValue
        let networkBand = before.flatMap { Self.tag("NetworkBand", in: $0) } ?? "3FFFFFFF"
        do {
            _ = try await post("/api/net/net-mode",
                               netModeBody(mode: keepMode, networkBand: networkBand, lte: lteMask, nr: nrMask))
            if let xml = try? await netModeXML() {
                let appliedLTE = Self.tag("LTEBand", in: xml) ?? ""
                let appliedNR = Self.tag("NRBand", in: xml) ?? ""
                let lteOK = appliedLTE.isEmpty
                    || Bands.normalizedMask(appliedLTE) == Bands.normalizedMask(lteMask)
                let nrOK = appliedNR.isEmpty
                    || Bands.normalizedMask(appliedNR) == Bands.normalizedMask(nrMask)
                if !lteOK || !nrOK { throw RouterError.api("BAND") }
            }
        } catch {
            if let before {
                _ = try? await post("/api/net/net-mode", netModeBody(
                    mode: Self.tag("NetworkMode", in: before) ?? "00",
                    networkBand: Self.tag("NetworkBand", in: before) ?? "3FFFFFFF",
                    lte: Self.tag("LTEBand", in: before) ?? "7FFFFFFFFFFFFFFF",
                    nr: Self.tag("NRBand", in: before) ?? "3FFFFFFFFFFFFFFF"))
            }
            throw error
        }
    }
    func setNetworkMode(_ mode: NetworkMode) async throws {
        // تغيير الوضع فقط: النطاقات المقفلة تبقى كما هي (كانت تُصفّر سابقاً)
        let before = try? await netModeXML()
        let networkBand = before.flatMap { Self.tag("NetworkBand", in: $0) } ?? "3FFFFFFF"
        let lte = before.flatMap { Self.tag("LTEBand", in: $0) } ?? "7FFFFFFFFFFFFFFF"
        let nr = before.flatMap { Self.tag("NRBand", in: $0) } ?? "3FFFFFFFFFFFFFFF"
        do {
            _ = try await post("/api/net/net-mode",
                               netModeBody(mode: mode.rawValue, networkBand: networkBand, lte: lte, nr: nr))
            if let xml = try? await netModeXML(),
               let applied = Self.tag("NetworkMode", in: xml), !applied.isEmpty,
               applied != mode.rawValue { throw RouterError.api("MODE") }
        } catch {
            if let before {
                _ = try? await post("/api/net/net-mode", netModeBody(
                    mode: Self.tag("NetworkMode", in: before) ?? "00",
                    networkBand: networkBand, lte: lte, nr: nr))
            }
            throw error
        }
    }
    /// تنشيط الدمج: إعادة تطبيق النطاقات الحالية لإيقاظ الاتصال الخامل
    func activateAggregation(lte: Set<BandOption>, nr: Set<BandOption>) async throws {
        if lte.isEmpty && nr.isEmpty, let current = try? await currentBands() {
            try await setBands(lte: current.lte, nr: current.nr, mode: .auto)
        } else {
            try await setBands(lte: lte, nr: nr, mode: .auto)
        }
    }
    func lockCell(freq: String, band: String, cellId: String, isNR: Bool) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><mode>\(isNR ? 1 : 0)</mode><enable>3</enable><freq>\(freq)</freq><band>\(band)</band><cellid>\(cellId)</cellid></request>"
        _ = try await post("/api/net/lock-freq", body)
        // تحقق إن كشف الإصدار حالة القفل؛ غياب الحقول لا يعني فشلاً
        if let xml = try? await get("/api/net/lock-freq"),
           let appliedFreq = Self.tag("freq", in: xml), !appliedFreq.isEmpty,
           appliedFreq != freq { throw RouterError.api("CELLLOCK") }
    }
    /// قفل الخلية الحالي إن كشفه الإصدار؛ nil يعني غير معروف لا يعني مفتوحاً
    func cellLockState() async -> CellLockState? {
        guard let xml = try? await get("/api/net/lock-freq"),
              let enable = Self.tag("enable", in: xml), !enable.isEmpty else { return nil }
        let freq = Self.tag("freq", in: xml) ?? ""
        return CellLockState(locked: enable != "0" && !freq.isEmpty, freq: freq,
                             band: Self.tag("band", in: xml) ?? "",
                             cellId: Self.tag("cellid", in: xml) ?? "",
                             isNR: (Self.tag("mode", in: xml) ?? "0") == "1")
    }
    func unlockCell() async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><mode>0</mode><enable>0</enable><freq></freq><band></band><cellid></cellid></request>"
        _ = try await post("/api/net/lock-freq", body)
        if let xml = try? await get("/api/net/lock-freq"),
           let enable = Self.tag("enable", in: xml), !enable.isEmpty, enable != "0" {
            throw RouterError.api("CELLLOCK")
        }
    }
    // MARK: - SMS والجهاز
    func smsList() async throws -> [SMSMessage] {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><PageIndex>1</PageIndex><ReadCount>50</ReadCount><BoxType>1</BoxType><SortType>0</SortType><Ascending>0</Ascending><UnreadPreferred>0</UnreadPreferred></request>"
        let xml = try await post("/api/sms/sms-list", body)
        return Self.blocks("Message", in: xml).map { b in
            SMSMessage(id: Self.tag("Index", in: b) ?? UUID().uuidString,
                       phone: Self.tag("Phone", in: b) ?? "",
                       content: Self.tag("Content", in: b) ?? "",
                       date: Self.tag("Date", in: b) ?? "",
                       isRead: (Self.tag("Smstat", in: b) ?? "1") == "1")
        }
    }
    func sendSMS(phone: String, text: String) async throws {
        let escaped = text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Index>-1</Index><Phones><Phone>\(phone)</Phone></Phones><Sca></Sca><Content>\(escaped)</Content><Length>\(text.count)</Length><Reserved>1</Reserved><Date></Date></request>"
        _ = try await post("/api/sms/send-sms", body)
    }
    func deleteSMS(index: String) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Index>\(index)</Index></request>"
        _ = try await post("/api/sms/delete-sms", body)
    }
    func markSMSRead(index: String) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Index>\(index)</Index></request>"
        _ = try await post("/api/sms/set-read", body)
    }
    func smsUnreadCount() async -> Int? {
        guard let xml = try? await get("/api/sms/sms-count") else { return nil }
        for tag in ["LocalUnread", "Unread", "NewMsg"] {
            if let v = Self.tag(tag, in: xml), let n = Int(v) { return n }
        }
        return nil
    }
    func reboot() async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Control>1</Control></request>"
        _ = try await post("/api/device/control", body)
        isLoggedIn = false
    }
}

// MARK: - ميزات متقدمة (كلها مفتوحة، بدون اشتراك)
// ملاحظة: مسارات HiLink تختلف قليلاً بين الإصدارات؛ نجرب المسار المعروف
// ونرجع خطأً واضحاً إن لم يدعمه إصدار الجهاز، بدون تخمين أوامر مدمرة.
extension HuaweiClient {
    static func esc(_ v: String) -> String {
        v.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
    }
    private func tryPaths(_ paths: [String], body: String) async throws {
        var last: Error = RouterError.invalidResponse
        for path in paths {
            do { _ = try await post(path, body); return }
            catch let e as RouterError {
                // خطأ جلسة: لا نكدّس POST ثانياً فوقه أبداً
                if case .sessionExpired = e { throw e }
                last = e
            } catch { last = error }
        }
        throw last
    }
    /// حظر مواقع فعلياً عبر فلتر URL في الراوتر
    func setBlockedSites(_ sites: [BlockedSite]) async throws {
        let urls = sites.filter { $0.enabled }
            .map { "<Url>\(Self.esc($0.domain))</Url>" }.joined()
        let on = sites.contains { $0.enabled } ? 1 : 0
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><UrlFilterStatus>\(on)</UrlFilterStatus><UrlFilterPolicy>0</UrlFilterPolicy><Urls>\(urls)</Urls></request>"
        try await tryPaths(["/api/security/url-filter"], body: body)
    }
    func blockedSites() async throws -> [BlockedSite] {
        let xml = try await get("/api/security/url-filter")
        return Self.blocks("Url", in: xml).map { BlockedSite(domain: $0) }
    }
    /// حظر جهاز بالـ MAC عبر فلتر MAC (قائمة حظر)
    func setBlockedMACs(_ macs: [String]) async throws {
        let list = macs.map { "<Mac>\(Self.esc($0))</Mac>" }.joined()
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><MacFilterStatus>\(macs.isEmpty ? 0 : 1)</MacFilterStatus><MacFilterPolicy>2</MacFilterPolicy><Macs>\(list)</Macs></request>"
        try await tryPaths(["/api/security/mac-filter"], body: body)
    }
    /// تحكم أسري: تقييد جهاز بوقت، حسب دعم الإصدار
    func setParentalRules(_ rules: [ParentalRule]) async throws {
        let items = rules.map { r in
            "<Rule><Mac>\(Self.esc(r.mac))</Mac><Name>\(Self.esc(r.name))</Name><StartTime>\(r.start)</StartTime><EndTime>\(r.end)</EndTime><Status>\(r.enabled ? 1 : 0)</Status></Rule>"
        }.joined()
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><ParentalControlStatus>\(rules.contains { $0.enabled } ? 1 : 0)</ParentalControlStatus><Rules>\(items)</Rules></request>"
        _ = try await post("/api/security/parental-control", body)
    }
    func setUPnP(_ on: Bool) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><UpnpStatus>\(on ? 1 : 0)</UpnpStatus></request>"
        try await tryPaths(["/api/security/upnp"], body: body)
    }
    func upnpStatus() async throws -> Bool {
        let xml = try await get("/api/security/upnp")
        return (Self.tag("UpnpStatus", in: xml) ?? "0") == "1"
    }
    func setDMZ(enabled: Bool, ip: String) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><DmzStatus>\(enabled ? 1 : 0)</DmzStatus><DmzIPAddress>\(Self.esc(ip))</DmzIPAddress></request>"
        try await tryPaths(["/api/security/dmz"], body: body)
    }
    /// تحويل منافذ (Virtual Servers)
    func setPortRules(_ rules: [PortRule]) async throws {
        let items = rules.enumerated().map { i, r in
            "<Server><Id>\(i + 1)</Id><VirtualServerStatus>\(r.enabled ? 1 : 0)</VirtualServerStatus><VirtualServerName>\(Self.esc(r.name))</VirtualServerName><VirtualServerWanPort>\(r.wanPort)</VirtualServerWanPort><VirtualServerLanPort>\(r.lanPort.isEmpty ? r.wanPort : r.lanPort)</VirtualServerLanPort><VirtualServerIPAddress>\(Self.esc(r.ip))</VirtualServerIPAddress><VirtualServerProtocol>\(r.proto)</VirtualServerProtocol></Server>"
        }.joined()
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Servers>\(items)</Servers></request>"
        _ = try await post("/api/security/special-applications", body)
    }
    func portRules() async throws -> [PortRule] {
        let xml = try await get("/api/security/special-applications")
        return Self.blocks("Server", in: xml).map { b in
            PortRule(id: Self.tag("Id", in: b) ?? UUID().uuidString,
                     name: Self.tag("VirtualServerName", in: b) ?? "",
                     wanPort: Self.tag("VirtualServerWanPort", in: b) ?? "",
                     lanPort: Self.tag("VirtualServerLanPort", in: b) ?? "",
                     ip: Self.tag("VirtualServerIPAddress", in: b) ?? "",
                     proto: Self.tag("VirtualServerProtocol", in: b) ?? "TCP/UDP",
                     enabled: (Self.tag("VirtualServerStatus", in: b) ?? "1") == "1")
        }
    }
    /// GameTurbo / HiGame: مسار الأندرويد المفكوك، POST واحد فقط
    /// (تجربة مسارات مخمّنة بعدة POST كانت تستهلك التوكنات وتطرد الجلسة)
    func setGameTurbo(_ on: Bool) async throws {
        // الأندرويد المفكوك: JSON لا XML، وXML بـHiGameStatus كان يرجع 100006 (خطأ باراميتر)
        let body = "{\"data\":{\"HiGameControlEnable\":\(on ? 1 : 0)}}"
        let text = try await post("/api/hilink/higamecontrol", body, contentType: "application/json")
        if text.contains("\"errcode\":0") || text.contains("\"errcode\": 0") { return }
        if let r = text.range(of: "\"errcode\":") {
            let code = text[r.upperBound...].prefix { $0.isNumber }
            if !code.isEmpty { throw RouterError.api(String(code)) }
        }
        throw RouterError.api("100006")
    }
    /// تعديل ملف APN موجود (الاسم/نقطة الوصول) ثم تعيينه افتراضياً عند الطلب
    func updateAPN(id: String, name: String, apn: String, makeDefault: Bool) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Profile><Index>\(id)</Index><Name>\(Self.esc(name))</Name><ApnName>\(Self.esc(apn))</ApnName><DialupNum>*99#</DialupNum><Username></Username><Password></Password><AuthMode>0</AuthMode><IpType>0</IpType></Profile></request>"
        _ = try await post("/api/dialup/profiles", body)
        let profiles = try await apnProfiles()
        guard let saved = profiles.first(where: { $0.id == id }), saved.apn == apn else {
            throw RouterError.api("APN")
        }
        if makeDefault { try await setDefaultAPN(index: id) }
    }
    /// إنشاء ملف APN جديد بأول رقم فاضي ثم التحقق من ظهوره
    func createAPN(name: String, apn: String, makeDefault: Bool) async throws {
        let existing = try await apnProfiles()
        let used = Set(existing.compactMap { Int($0.id) })
        var index = 1
        while used.contains(index) { index += 1 }
        try await updateAPN(id: String(index), name: name, apn: apn, makeDefault: makeDefault)
    }
    func deleteAPN(id: String) async throws {
        let body = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><request><Delete>\(id)</Delete></request>"
        _ = try await post("/api/dialup/profiles", body)
        let profiles = try await apnProfiles()
        if profiles.contains(where: { $0.id == id }) { throw RouterError.api("APN") }
    }
    /// وضع DNS الحالي فعلياً: تلقائي/يدوي مع القيم، لخانة DNS
    func dnsMode() async throws -> (manual: Bool, primary: String, secondary: String) {
        let state = try await dnsState()
        if state.manual { return (true, state.primary, state.secondary) }
        let values = try await dnsSettings()
        return (false, values.primary, values.secondary)
    }
    func gameTurboStatus() async -> Bool? {
        guard let text = try? await get("/api/hilink/higame") else { return nil }
        // الرد JSON فيه HiGameControlEnable كما في الأندرويد المفكوك
        if let r = text.range(of: "\"HiGameControlEnable\"") {
            let tail = text[r.upperBound...].drop { !$0.isNumber }
            if let first = tail.first { return first != "0" }
        }
        for tag in ["HiGameControlEnable", "HiGameStatus", "GameMode", "Status"] {
            if let v = Self.tag(tag, in: text) { return v == "1" }
        }
        return nil
    }
    func dmzStatus() async -> (enabled: Bool, ip: String)? {
        guard let xml = try? await get("/api/security/dmz") else { return nil }
        return ((Self.tag("DmzStatus", in: xml) ?? "0") == "1",
                Self.tag("DmzIPAddress", in: xml) ?? "")
    }
    /// فحص تحديث البرمجية وCWMP قراءةً فقط كما في الأصلي
    func onlineUpdateStatus() async -> String {
        for path in ["/api/online-update/check-new-version", "/api/online-update/status"] {
            if let xml = try? await get(path) {
                for tag in ["version", "Version", "NewVersion", "status", "Status"] {
                    if let v = Self.tag(tag, in: xml), !v.isEmpty { return v }
                }
                return "لا تحديث ظاهر"
            }
        }
        return "غير مدعوم في هذا الإصدار"
    }
    func cwmpStatus() async -> String {
        guard let xml = try? await get("/api/cwmp/basic-info") else { return "غير مدعوم في هذا الإصدار" }
        return Self.tag("CwmpStatus", in: xml) ?? Self.tag("Status", in: xml) ?? "مقروء من المودم"
    }
}
