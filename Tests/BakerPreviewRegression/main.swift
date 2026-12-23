// Run with tools/test_formula_preview.py; exercises the current app renderer in WebKit.
import AppKit

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
let resources = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let output = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
Task { @MainActor in
    var checks = 0
    var failures: [String] = []
    let renderer = FormulaPreviewRenderer(resourceURL: resources)
    func check(_ value: Bool, _ label: String) {
        checks += 1
        if !value { failures.append(label); print("FAIL", label) }
    }
    var fixtures: [(String, String)] = [
        ("operators", #"\operatorname{ e x p }(-x)+\log x+\sin x"#),
        ("big", #"\big(c_r^2d_r(\mathbf{x})^2+3c_rd_r(\mathbf{x})+3\big)"#),
        ("piecewise", #"\phi_r(x)=\left\{\begin{aligned}{}&{}&{}&(1-d_r(x)^2/c_r^2)^5,&d_r(x)\leq c_r,\\{}&{}&{}&0,&d_r(x)>c_r.\end{aligned}\right."#),
        ("legacy-bold", #"\phi_r(x;{\bf p}_r)"#),
        ("accents", #"\hat{x}+\vec{v}+\overline{AB}+\dot{x}+\ddot{x}"#),
        ("limits", #"\displaystyle\sum\limits_{n=0}^{\infty}\frac{x^n}{n!}=\exp(x)"#),
        ("binomial", #"\binom{n}{k}+\boldsymbol{\alpha}+\pmod{n}"#),
        ("annotations", #"\underbrace{a+b}_{n}\overset{!}{=}c\xrightarrow{\Delta}d"#),
        ("starred-operator", #"\operatorname*{arg\,max}_{x} f(x)+\varlimsup_{n\to\infty}x_n"#),
        ("matrix", #"\begin{pmatrix}a&b\\c&d\end{pmatrix}"#),
        ("cases", #"f(x)=\begin{cases}x^2&x>0\\0&\text{otherwise}\end{cases}"#),
        ("chemistry", #"\ce{2 H2 + O2 -> 2 H2O}"#),
        ("ions", #"\ce{SO4^2- + Ba^2+ -> BaSO4 v}"#),
        ("equilibrium", #"\ce{N2 + 3 H2 <=> 2 NH3}"#),
        ("isotope", #"\ce{^{14}_{6}C -> ^{14}_{7}N + e-}"#),
        ("hydrate", #"\ce{CuSO4 * 5 H2O}"#),
        ("plain-chemistry", #"\mathrm{SO_4}^{2-}+{}^{14}_{6}\mathrm{C}"#),
        ("delimited", #"$$\frac{a}{b}+\sqrt{x}$$"#),
        ("delimited-derivatives", #"\(\bar{w}_6=\frac{\partial f}{\partial w_6}=1\) (seed)"# + "\n" + #"\(\bar{w}_5=\bar{w}_6\cdot\frac{\partial w_6}{\partial w_5}=1\)"#),
        ("delimited-label", #"\[x=1\] (seed_1 & 50%)"#),
        ("ocr-small-caps", #"\textsc{x}+\textsc{2}=5"#),
        ("ocr-fenced", "```latex\n" + #"\frac{a}{b}"# + "\n```"),
        ("ocr-slanted", #"\textsl{reaction rate} \quad \textsf{initial condition}"#),
        ("ocr-aligned-star", #"\begin{aligned*}x&=1\\y&=2\end{aligned*}"#),
        ("ocr-escaped-annotation", #"$x=1$ (cost \$3, 5\%)"#),
        ("local-label", #"x=1\label{eq:test}"#),
        ("macro-shadows-katex-shorthand", #"\newcommand{\R}{\mathbf{R}}\R^2"#),
        ("physical-unit", #"\pu{1.23e-4 mol/L}"#),
        ("compound-unit", #"\pu{mPa s}+\pu{kg m/s2}"#),
        ("reaction-conditions", #"\ce{2H2O ->[electrolysis] 2H2 ^ + O2 ^}"#),
        ("reaction-phases", #"\ce{Ag+(aq) + Cl-(aq) -> AgCl(s) v}"#),
        ("redox", #"\ce{MnO4- + 8H+ + 5e- -> Mn^2+ + 4H2O}"#),
        ("coordination", #"\ce{[Fe(CN)6]^4-}"#),
        ("chemical-bonds", #"\ce{H3C-CH=CH-CH3}"#),
        ("chemical-radical", #"\ce{^.OH + H^. -> H2O}"#),
        ("isotope-decay", #"\ce{^{238}_{92}U -> ^{234}_{90}Th + ^{4}_{2}He}"#),
        ("unicode-chemistry", #"\ce{N₂ + 3 H₂ ⇌ 2 NH₃}"#),
        ("unicode-math", "x²−y²≤α"),
        ("unicode-text", #"\text{반응 속도 / 截面 / löslig}"#),
        ("quantum", #"\braket{\phi|\psi}+A^\dagger"#),
        ("nested-delimiters", #"\left\lVert\frac{\langle A\rangle}{\sqrt{1+\sum_{j=0}^n j}}\right\rVert"#),
        ("large-matrix", #"\begin{bmatrix}"# + Array(repeating: Array(repeating: #"\frac{x}{y}"#, count: 10).joined(separator: "&"), count: 8).joined(separator: #"\\"#) + #"\end{bmatrix}"#),
        ("wide-equation", Array(repeating: #"\frac{x^2}{y_0}"#, count: 44).joined(separator: "+")),
        ("ocr-verbatim", #"\(\verb|rate  %  constant|\)"#),
        ("safe-text", #"\text{<script>alert(1)</script>}"#)
    ]
    fixtures += LatexWhitespace.standardOperators.sorted().map { ("operator-" + $0, "\\" + $0 + " x") }
    check(LatexWhitespace.compact(#"\pu{mPa s} + \textsc{rate constant} + \texttt{reaction time}"#) ==
          #"\pu{mPa s}+\textsc{rate constant}+\texttt{reaction time}"#, "Units and font commands preserve significant spaces")
    check(LatexWhitespace.compact(LatexWhitespace.previewBody(#"\(\verb|rate  %  constant|\)"#)) ==
          #"\verb|rate  %  constant|"#, "Verbatim text keeps whitespace and literal comment characters")
    check(LatexWhitespace.previewBody("```latex\n" + #"\(x=1\)"# + "\n```") == "x=1", "Complete OCR fence is removed for the preview")
    check(LatexWhitespace.previewBody("```latex\nx=1") == "```latex\nx=1", "Partial OCR fence is preserved")
    check(LatexWhitespace.mathBody(#"\(x=1\) \(y=2\)"#) == "\\begin{gathered}x=1\n\\\\\ny=2\\end{gathered}", "Separate math spans keep separate rows")
    for source in [#"\(x=1\) \(y=2"#, #"\(x=1\) \unknown{y}"#, #"x+\text{literal \(value\)}"#] {
        check(LatexWhitespace.mathBody(source) == source, "Incomplete or ambiguous source is preserved: " + source)
    }
    do {
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        if CommandLine.arguments.count > 3 {
            let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3]))
            let examples = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            let names = examples.keys.filter { $0.hasPrefix("keynote-user-") }.sorted()
            check(names.count == 3, "Three reported Keynote failures supplied")
            for name in names {
                if let value = examples[name] as? [String: String], let converted = value["converted"] { fixtures.append((name, converted)) }
                else { check(false, "Missing converted fixture " + name) }
            }
        }
        for (label, source) in fixtures {
            do {
                let start = Date()
                let image = try await renderer.render(source)
                check(image.size.width > 32 && image.size.height > 32, label)
                let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
                check(bitmap.pixelsWide == Int(image.size.width * 2) && bitmap.pixelsHigh == Int(image.size.height * 2), label + " Retina scale")
                let png = bitmap.representation(using: .png, properties: [:])!
                try png.write(to: output.appendingPathComponent(label + ".png"))
                // A full padding border must survive initial font loading and snapshotting.
                let edges = [(0,0),(bitmap.pixelsWide-1,0),(0,bitmap.pixelsHigh-1),(bitmap.pixelsWide-1,bitmap.pixelsHigh-1)]
                check(edges.allSatisfy { x,y in
                    guard let colour = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { return false }
                    return colour.redComponent > 0.95 && colour.greenComponent > 0.95 && colour.blueComponent > 0.95
                }, label + " padding")
                let containsInk = stride(from: 16, to: max(17, bitmap.pixelsHigh - 16), by: 3).contains { y in
                    stride(from: 16, to: max(17, bitmap.pixelsWide - 16), by: 3).contains { x in
                        guard x < bitmap.pixelsWide, y < bitmap.pixelsHigh,
                              let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { return false }
                        return color.redComponent < 0.75
                    }
                }
                check(containsInk, label + " produces visible glyphs")
                print("PASS",label,bitmap.pixelsWide,bitmap.pixelsHigh,String(format:"%.3fs",Date().timeIntervalSince(start)))
            } catch { check(false,label + ": " + error.localizedDescription) }
        }
        for source in [#"\href{https://example.com}{x}"#, #"\includegraphics{https://example.com/x.png}"#, #"\chemfig{H-O-H}"#, #"\ch{H2O}"#, #"\unknowncommand{x}"#, "```latex\nx=1", #"\eqref{eq:outside}"#, #"\SI{9.81}{\meter}"#, #"\frac{a}{"#, #"\def\a{\a}\a"#, Array(repeating: "W", count: 500).joined(separator: "+"), String(repeating:"x",count:8001), ""] {
            do { _ = try await renderer.render(source); check(false,"Expected source fallback: " + String(source.prefix(40))) }
            catch { check(true,"Source fallback"); print("EXPECTED",String(source.prefix(40)),error.localizedDescription) }
        }
        let unit = try await renderer.render(#"\pu{mPa s}"#)
        let joinedUnit = try await renderer.render(#"\pu{mPas}"#)
        check(unit.size.width > joinedUnit.size.width, "Physical unit spacing survives rendering")
        let notation = try await renderer.render(#"\textsc{rate constant}"#)
        let joinedNotation = try await renderer.render(#"\textsc{rateconstant}"#)
        check(notation.size.width > joinedNotation.size.width, "Small-cap fallback preserves word separation")
        let first = try await renderer.render(#"\ce{H2O}"#)
        let cached = try await renderer.render(#"\ce{H2O}"#)
        check(first === cached,"Same-source cache reuse")
        renderer.clearCache()
        let rebuilt = try await renderer.render(#"\ce{H2O}"#)
        check(rebuilt !== first,"Cache clear regenerates snapshot")
        async let a = renderer.render(#"\sqrt{1+x^2}"#)
        async let b = renderer.render(#"\ce{CO2}"#)
        let both = try await (a,b)
        check(both.0.size != both.1.size,"Queued snapshots stay associated with their source")
        let cancelled = Task { try await renderer.render(#"\int_0^1 x^2\,dx"#) }
        cancelled.cancel()
        do { _ = try await cancelled.value; check(false,"Cancelled render") }
        catch is CancellationError { check(true,"Cancelled render") }
        let interrupted = Task { try await renderer.render(#"\int_0^2\sin(x)\,dx"#) }
        await Task.yield()
        interrupted.cancel()
        do { _ = try await interrupted.value; check(false,"Active render cancellation") }
        catch is CancellationError { check(true,"Active render cancellation") }
        _ = try await renderer.render(#"\ce{AgCl}"#)
        check(true,"Renderer recovers after cancellation")
        let clearing = Task { try await renderer.render(#"\int_0^7 x\,dx"#) }
        await Task.yield()
        renderer.clearCache()
        do { _ = try await clearing.value; check(false,"Cache clear cancels in-flight rendering") }
        catch is CancellationError { check(true,"Cache clear cancels in-flight rendering") }
        check(renderer.resourceState["queuedRequests"] as? Int == 0 && renderer.resourceState["webViewRetained"] as? Bool == false, "Cache clear releases renderer and queued requests")
        _ = try await renderer.render("x+7")
        check(true,"Renderer recovers after cache clear")
        let blockedDirectory = output.appendingPathComponent("blocked-renderer")
        try FileManager.default.createDirectory(at: blockedDirectory, withIntermediateDirectories: true)
        try "<html><script>window.bakerPreview = () => new Promise(() => {});</script></html>".write(to: blockedDirectory.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        let blocked = FormulaPreviewRenderer(resourceURL: blockedDirectory)
        var attempted = 0
        let requests = (0..<24).map { index in Task { @MainActor in
            attempted += 1
            return try await blocked.render("x+\(index)")
        } }
        while attempted < requests.count { await Task.yield() }
        check(blocked.resourceState["queuedRequests"] as? Int == 16, "Renderer bounds its waiting queue")
        blocked.clearCache()
        var cancelledCount = 0, limitedCount = 0
        for request in requests {
            do { _ = try await request.value; check(false, "Blocked renderer unexpectedly completed") }
            catch is CancellationError { cancelledCount += 1 }
            catch let error as BakerError where error.code == .resourceLimit { limitedCount += 1 }
        }
        check(cancelledCount == 17 && limitedCount == 7, "Cache clear resumes all accepted requests; excess work is rejected")
        let defined = try await renderer.render(#"\gdef\bakerprivate{q}\bakerprivate"#)
        check(defined.size.width > 0,"Per-equation macro definition")
        do { _ = try await renderer.render(#"\bakerprivate"#); check(false,"Macro isolation") }
        catch { check(true,"Macro isolation") }
    } catch { check(false,"Unexpected: " + error.localizedDescription) }
    print("RESULT",checks,"checks",failures.count,"failures")
    fflush(stdout)
    exit(failures.isEmpty ? 0 : 1)
}
application.run()
