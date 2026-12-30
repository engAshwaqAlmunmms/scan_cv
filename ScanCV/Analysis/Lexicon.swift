import Foundation

/// Word lists that help recognize titles, companies, places and skills in both languages.
/// They only classify text that is already in the CV; nothing here is ever added to a profile.
enum Lexicon {
    // MARK: Job titles

    private static let titleWords = Set("""
    engineer developer manager director designer analyst consultant architect specialist officer coordinator administrator admin \
    assistant associate accountant auditor nurse doctor physician pharmacist teacher lecturer professor instructor trainer researcher \
    scientist technician supervisor lead leader head chief ceo cto cfo coo president intern trainee representative executive agent \
    editor writer translator lawyer attorney secretary receptionist operator programmer tester planner buyer cashier driver chef \
    photographer producer strategist recruiter partner founder cofounder owner advisor adviser marketer controller clerk inspector \
    مهندس مهندسه مطور مطوره مدير مديره مصمم مصممه محلل محلله مستشار مستشاره اخصائي اخصائيه مسؤول مسؤوله مسوول مسووله منسق منسقه \
    مشرف مشرفه رئيس رئيسه محاسب محاسبه مدقق مدققه ممرض ممرضه طبيب طبيبه صيدلي صيدلانيه معلم معلمه محاضر محاضره استاذ استاذه \
    مدرب مدربه باحث باحثه عالم فني فنيه قائد قائده متدرب متدربه مندوب مندوبه مساعد مساعده محرر محرره كاتب كاتبه مترجم مترجمه \
    محامي محاميه محام سكرتير سكرتيره موظف موظفه مبرمج مبرمجه مخطط مخططه مؤسس مؤسسه موسس موسسه شريك وكيل نائب مراقب مختص مختصه
    """.split(whereSeparator: \.isWhitespace).map { String($0).matchKey })

    enum TitleStrength { case none, weak, strong }

    /// English titles end with the role ("Senior iOS Engineer"); Arabic titles start with it ("مهندس برمجيات").
    static func titleStrength(_ text: String) -> TitleStrength {
        let main = text.components(separatedBy: CharacterSet(charactersIn: "(,،")).first ?? text
        let words = main.matchKey.split(separator: " ").map(String.init)
        guard !words.isEmpty, words.count <= 10 else { return .none }
        let core = words.filter { !["i", "ii", "iii", "1", "2", "3"].contains($0) }
        if let edge = text.isMostlyArabic ? core.first : core.last, titleWords.contains(edge) { return .strong }
        return words.contains(where: titleWords.contains) ? .weak : .none
    }

    // MARK: Companies

    private static let companyPattern = Pattern("""
    (?<!\\p{L})(?:inc|ltd|llc|llp|plc|gmbh|corp|corporation|company|co|group|holding|holdings|solutions|technologies|technology|\
    systems|services|software|digital|labs?|studio|studios|agency|bank|hospital|clinic|university|college|school|ministry|authority|\
    foundation|institute|center|centre|airlines|telecom|consulting|partners|industries|\
    شركة|مؤسسة|مجموعة|بنك|مصرف|وزارة|هيئة|جامعة|كلية|مدرسة|مدارس|مستشفى|عيادة|مركز|معهد|أمانة|بلدية|وكالة|جمعية|مصنع|الهيئة|المؤسسة|الشركة)(?!\\p{L})
    """)

    static func looksLikeCompany(_ text: String) -> Bool { companyPattern.matches(text) }

    // MARK: Employment types

    private static let employmentPattern = Pattern("""
    (?<!\\p{L})(?:full[- ]?time|part[- ]?time|contract(?:or)?|freelance|internship|temporary|\
    دوام كامل|دوام جزئي|عقد|عمل حر|مستقل|تدريب تعاوني|تدريب صيفي|دوام مؤقت)(?!\\p{L})
    """)

    static func employmentType(in text: String) -> String? { employmentPattern.first(in: text)?.text }

    // MARK: Places

    static let countries: [String: String] = {
        var result: [String: String] = [:]
        for region in Locale.Region.isoRegions where region.identifier.count == 2 {
            for code in ["en", "ar"] {
                if let name = Locale(identifier: code).localizedString(forRegionCode: region.identifier) { result[name.matchKey] = region.identifier }
            }
        }
        let aliases = ["KSA": "SA", "Kingdom of Saudi Arabia": "SA", "Saudi": "SA", "السعودية": "SA", "UAE": "AE", "U.A.E": "AE", "الإمارات": "AE",
                       "USA": "US", "U.S.A": "US", "UK": "GB", "U.K": "GB", "England": "GB", "الكويت": "KW", "مصر": "EG", "الأردن": "JO", "قطر": "QA", "Turkey": "TR"]
        for (name, code) in aliases { result[name.matchKey] = code }
        return result
    }()

    private static let cities = Set("""
    Riyadh|Jeddah|Jiddah|Makkah|Mecca|Madinah|Medina|Dammam|Khobar|Al Khobar|Dhahran|Abha|Tabuk|Buraidah|Buraydah|Hail|Najran|Jazan|Jizan|Taif|Yanbu|Jubail|Al Ahsa|Hofuf|Qatif|Khamis Mushait|Al Baha|Sakaka|Arar|NEOM|\
    Dubai|Abu Dhabi|Sharjah|Ajman|Al Ain|Doha|Manama|Kuwait City|Muscat|Salalah|Cairo|Giza|Alexandria|Mansoura|Amman|Irbid|Zarqa|Beirut|Tripoli|Damascus|Aleppo|Baghdad|Basra|Erbil|Sanaa|Aden|Khartoum|Tunis|Sfax|Algiers|Oran|Rabat|Casablanca|Marrakesh|Ramallah|Gaza|Nablus|Jerusalem|\
    London|Manchester|Birmingham|Edinburgh|Dublin|Paris|Lyon|Berlin|Munich|Hamburg|Frankfurt|Madrid|Barcelona|Lisbon|Rome|Milan|Amsterdam|Rotterdam|Brussels|Zurich|Geneva|Vienna|Prague|Warsaw|Budapest|Stockholm|Oslo|Copenhagen|Helsinki|Athens|Istanbul|Ankara|Izmir|Moscow|\
    New York|San Francisco|Los Angeles|Seattle|Chicago|Boston|Austin|Dallas|Houston|Washington|Atlanta|Miami|Denver|San Diego|San Jose|Toronto|Vancouver|Montreal|Ottawa|Calgary|\
    Mumbai|Delhi|New Delhi|Bangalore|Bengaluru|Hyderabad|Chennai|Pune|Kolkata|Karachi|Lahore|Islamabad|Dhaka|Colombo|Manila|Quezon City|Cebu|Jakarta|Kuala Lumpur|Singapore|Bangkok|Hanoi|Hong Kong|Shanghai|Beijing|Tokyo|Osaka|Seoul|Sydney|Melbourne|Brisbane|Perth|Auckland|\
    Nairobi|Lagos|Accra|Johannesburg|Cape Town|Addis Ababa|São Paulo|Mexico City|Buenos Aires|Bogotá|\
    الرياض|جدة|مكة|مكة المكرمة|المدينة|المدينة المنورة|الدمام|الخبر|الظهران|أبها|تبوك|بريدة|حائل|نجران|جازان|جيزان|الطائف|ينبع|الجبيل|الأحساء|الهفوف|القطيف|خميس مشيط|الباحة|سكاكا|عرعر|نيوم|\
    دبي|أبوظبي|أبو ظبي|الشارقة|عجمان|العين|الدوحة|المنامة|مدينة الكويت|مسقط|صلالة|القاهرة|الجيزة|الإسكندرية|المنصورة|عمان|إربد|الزرقاء|بيروت|طرابلس|دمشق|حلب|بغداد|البصرة|أربيل|صنعاء|عدن|الخرطوم|تونس|الجزائر|الرباط|الدار البيضاء|رام الله|غزة|نابلس|القدس|لندن|باريس|برلين|إسطنبول|نيويورك
    """.components(separatedBy: "|").map(\.matchKey))

    static func isCountry(_ text: String) -> Bool { countries[text.matchKey] != nil }
    static func isCity(_ text: String) -> Bool { cities.contains(text.matchKey) }

    static func isRemote(_ text: String) -> Bool { ["remote", "hybrid", "عن بعد"].map(\.matchKey).contains(text.matchKey) }

    /// True when every comma-separated piece is a known place, such as "Riyadh, Saudi Arabia".
    static func isLocation(_ text: String) -> Bool {
        let parts = text.components(separatedBy: CharacterSet(charactersIn: ",،")).map(\.tidied).filter { !$0.isEmpty }
        return !parts.isEmpty && parts.allSatisfy { isCountry($0) || isCity($0) || isRemote($0) }
    }

    // MARK: Skills

    private static let skillLists: [(SkillCategory, String)] = [
        (.programming, "Swift|Objective-C|Python|Java|JavaScript|TypeScript|Kotlin|C|C++|C#|Go|Golang|Rust|Ruby|PHP|Dart|Scala|R|MATLAB|Perl|SQL|HTML|HTML5|CSS|CSS3|Bash|Shell|VBA|Visual Basic|Assembly|Haskell|Lua|Groovy|PL/SQL|T-SQL|Solidity"),
        (.frameworks, "SwiftUI|UIKit|Combine|Core Data|SwiftData|Core ML|ARKit|MapKit|React|React Native|React.js|Angular|Vue|Vue.js|Next.js|Node.js|Express|Express.js|Django|Flask|FastAPI|Spring|Spring Boot|Laravel|Rails|Ruby on Rails|.NET|.NET Core|ASP.NET|Flutter|jQuery|Bootstrap|Tailwind|Tailwind CSS|TensorFlow|PyTorch|Keras|scikit-learn|Pandas|NumPy|Jetpack Compose|Hibernate|Symfony|GraphQL|RxSwift|XCTest|JUnit|Redux"),
        (.databases, "MySQL|PostgreSQL|Postgres|MongoDB|SQLite|Oracle|Oracle Database|SQL Server|Microsoft SQL Server|Redis|Realm|Cassandra|DynamoDB|MariaDB|Elasticsearch|Neo4j|Firestore|Snowflake|BigQuery"),
        (.tools, "Git|GitHub|GitLab|Bitbucket|Xcode|Android Studio|Visual Studio|VS Code|IntelliJ|Eclipse|Fastlane|Jenkins|CocoaPods|Swift Package Manager|Docker|Kubernetes|Terraform|Ansible|Postman|Figma|Sketch|Adobe XD|Photoshop|Illustrator|npm|Gradle|Maven|Webpack|CI/CD|GitHub Actions|Bitrise|SonarQube|Selenium|Tableau|Power BI|Excel|Microsoft Excel|Microsoft Office|MS Office|AutoCAD|Revit|SPSS|SAP|TestFlight|Charles|Instruments"),
        (.platforms, "iOS|iPadOS|watchOS|macOS|Android|Linux|Ubuntu|Windows|Windows Server|Unix|AWS|Amazon Web Services|Azure|Microsoft Azure|Google Cloud|GCP|Firebase|Heroku|Salesforce|WordPress|Shopify|ServiceNow|VMware|SharePoint"),
        (.projectManagement, "Jira|Confluence|Trello|Asana|Monday|Monday.com|Notion|ClickUp|Microsoft Project|MS Project|Primavera|Primavera P6|Basecamp|Azure DevOps|Linear"),
        (.personal, "Communication|Communication Skills|Teamwork|Team Work|Collaboration|Problem Solving|Problem-solving|Time Management|Creativity|Adaptability|Critical Thinking|Attention to Detail|Work Ethic|Flexibility|Negotiation|Presentation|Presentation Skills|Public Speaking|Self-motivated|Customer Service|التواصل|مهارات التواصل|العمل الجماعي|العمل ضمن فريق|حل المشكلات|إدارة الوقت|الإبداع|التفكير النقدي|التفاوض|المرونة|العرض والإلقاء|خدمة العملاء|العمل تحت الضغط|التفكير التحليلي"),
        (.leadership, "Leadership|Team Leadership|Team Management|Mentoring|Coaching|Strategic Planning|Project Management|Product Management|Stakeholder Management|Change Management|Risk Management|People Management|Decision Making|Delegation|Budgeting|Agile|Scrum|Kanban|القيادة|قيادة الفرق|إدارة الفرق|إدارة المشاريع|التخطيط|التخطيط الاستراتيجي|إدارة المخاطر|إدارة التغيير|اتخاذ القرار|التوجيه والإرشاد|إدارة الميزانية"),
        (.languages, "Arabic|English|French|German|Spanish|Italian|Portuguese|Turkish|Urdu|Hindi|Persian|Farsi|Chinese|Mandarin|Japanese|Korean|Russian|Dutch|Malay|Indonesian|Tagalog|Filipino|Bengali|Swedish|Hebrew|العربية|الإنجليزية|الانجليزية|الفرنسية|الألمانية|الإسبانية|الإيطالية|التركية|الأردية|الهندية|الفارسية|الصينية|اليابانية|الكورية|الروسية")
    ]

    private static let skills: [String: SkillCategory] = {
        var result: [String: SkillCategory] = [:]
        for (category, list) in skillLists { for name in list.components(separatedBy: "|") { result[name.matchKey] = category } }
        return result
    }()

    static func skillCategory(_ name: String) -> SkillCategory? { skills[name.matchKey] }

    private static let languagePrefix: Pattern = {
        let names = skillLists.first { $0.0 == .languages }!.1.components(separatedBy: "|").sorted { $0.count > $1.count }
        return Pattern("^(?:اللغة\\s+)?(\(names.joined(separator: "|")))(?!\\p{L})(?:\\s+language)?(.*)$")
    }()

    /// Splits "English (Fluent)" into the language and its level.
    static func spokenLanguage(_ text: String) -> (name: String, level: String)? {
        guard let match = languagePrefix.first(in: text.tidied), let name = match.groups[1] else { return nil }
        let level = (match.groups[2] ?? "").trimmingCharacters(in: CharacterSet(charactersIn: " ()[]:-–—،,|\t"))
        return level.wordCount <= 5 ? (name, level) : nil
    }

    /// Technologies named in running text. Names that are also everyday words are matched by exact case only.
    static func technologies(in text: String) -> [String] {
        technologyPatterns.compactMap { pattern in pattern.first(in: text).map { ($0.range.lowerBound, $0.text) } }
            .filter { !["express", "linear", "monday", "notion", "spring", "charles", "excel", "sketch", "instruments", "oracle", "combine", "swift", "react", "ruby", "rust", "realm", "windows", "shell", "eclipse", "assembly", "rails", "confluence"].contains($0.1) }
            .sorted { $0.0 < $1.0 }
            .map(\.1)
    }

    private static let technologyPatterns: [Pattern] = {
        let skipped: Set<String> = ["C", "R", "Go", "SQL Server", "Presentation"]
        let categories: Set<SkillCategory> = [.programming, .frameworks, .databases, .tools, .platforms, .projectManagement]
        return skillLists.filter { categories.contains($0.0) }.flatMap { $0.1.components(separatedBy: "|") }.filter { !skipped.contains($0) }
            .map { Pattern("(?<![\\p{L}\\d.])\(NSRegularExpression.escapedPattern(for: $0))(?![\\p{L}\\d+#])(?!\\.\\p{L})") }
    }()
}
