'use strict';
// Compatibility is limited to preview syntax. Escapes, comments and verbatim text stay opaque.
const previewCommands = /%[^\r\n]*|\\verb\*?([^a-zA-Z\s]).*?\1|\\(?:begin|end)\s*\{aligned\*\}|\\newcommand\s*\{\\R\}|\\(?:[a-zA-Z]+|[^\r\n])/g;
function compatibleSource(source) {
    let customRealCommand = false;
    return source.replace(previewCommands, (token, _, offset) => {
        // KaTeX's mathematical \\ch alias is not chemformula's braced language.
        if ((token === '\\ch' || token === '\\chemfig') && /^\s*\{/.test(source.slice(offset + token.length))) {
            throw new Error('This chemistry language is unsupported; use mhchem \\ce{...} for formula notation.');
        }
        if (/^\\(?:begin|end)\s*\{aligned\*\}$/.test(token)) return token.replace('aligned*', 'aligned');
        // KaTeX predefines \\R. A document can declare its own meaning for this command.
        if (!customRealCommand && /^\\newcommand\s*\{\\R\}$/.test(token)) {
            customRealCommand = true;
            return token.replace('newcommand', 'renewcommand');
        }
        return token;
    });
}
window.bakerPreview = async function (source) {
    if (source.startsWith('```') || source.endsWith('```')) {
        throw new Error('The formula contains an incomplete Markdown code fence.');
    }
    const target = document.getElementById('formula');
    target.replaceChildren();
    // New options and macro state for every equation; definitions cannot leak to history.
    katex.render(compatibleSource(source), target, {
        displayMode: true, output: 'htmlAndMathml', throwOnError: true,
        trust: () => { throw new Error('Links, external images and HTML are disabled in formula previews.'); },
        // Keep fraction/radical rules visible when a long snapshot is fitted to a narrow workspace.
        strict: 'error', minRuleThickness: 0.06, maxExpand: 1000, maxSize: 20,
        // OCR can emit small caps. Use regular text for the preview when the face is unavailable.
        macros: { '\\textsc': '\\text{#1}', '\\textsl': '\\textit{#1}', '\\label': '\\@firstoftwo{}{#1}' }
    });
    // Trigger style/layout first so WebKit starts fetching the selected local fonts.
    target.getBoundingClientRect();
    await document.fonts.ready;
    if (Array.from(document.fonts).some(font => font.status === 'error')) {
        throw new Error('A bundled formula font could not be loaded.');
    }
    // Background WebKit surfaces do not reliably receive animation frames.
    // Reading bounds below forces layout after all requested fonts are loaded.
    const bounds = target.getBoundingClientRect();
    const width = Math.ceil(Math.max(bounds.width, target.scrollWidth));
    const height = Math.ceil(Math.max(bounds.height, target.scrollHeight));
    if (!width || !height || width > 4096 || height > 2048 || width * height > 4000000) {
        throw new Error('Formula preview exceeds its image size limit.');
    }
    return { width, height };
};
