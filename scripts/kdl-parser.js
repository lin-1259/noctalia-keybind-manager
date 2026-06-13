// KDL Keybind Parser for niri config
// Lightweight parser focused on niri's keybind syntax
// Handles: binds {}, include, comments, multi-line actions

.pragma library

var KDLParser = (function() {
    "use strict";

    // ── Token types ──
    var T_EOF = 0, T_IDENT = 1, T_STRING = 2, T_LBRACE = 3, T_RBRACE = 4,
        T_SEMI = 5, T_NEWLINE = 6, T_SLASHDASH = 7, T_LINECOMMENT = 8,
        T_BLOCKCOMMENT = 9, T_EQUALS = 10;

    // ── Tokenizer ──
    function tokenize(text) {
        var tokens = [];
        var i = 0, len = text.length;
        while (i < len) {
            var ch = text[i];
            // whitespace (not newline)
            if (ch === ' ' || ch === '\t' || ch === '\r') { i++; continue; }
            // newline
            if (ch === '\n') { tokens.push({ type: T_NEWLINE, pos: i }); i++; continue; }
            // single-line comment
            if (ch === '/' && i + 1 < len && text[i + 1] === '/') {
                var end = text.indexOf('\n', i);
                if (end === -1) end = len;
                var commentText = text.substring(i + 2, end).trim();
                tokens.push({ type: T_LINECOMMENT, value: commentText, pos: i });
                i = end;
                continue;
            }
            // block comment
            if (ch === '/' && i + 1 < len && text[i + 1] === '*') {
                var end2 = text.indexOf('*/', i + 2);
                if (end2 === -1) end2 = len; else end2 += 2;
                var bcomment = text.substring(i + 2, end2 - 2).trim();
                tokens.push({ type: T_BLOCKCOMMENT, value: bcomment, pos: i });
                i = end2;
                continue;
            }
            // slashdash (/-) — block comment for next node
            if (ch === '/' && i + 1 < len && text[i + 1] === '-') {
                tokens.push({ type: T_SLASHDASH, pos: i });
                i += 2;
                continue;
            }
            // braces
            if (ch === '{') { tokens.push({ type: T_LBRACE, pos: i }); i++; continue; }
            if (ch === '}') { tokens.push({ type: T_RBRACE, pos: i }); i++; continue; }
            // equals
            if (ch === '=') { tokens.push({ type: T_EQUALS, pos: i }); i++; continue; }
            // string
            if (ch === '"') {
                var j = i + 1, escaped = false;
                while (j < len) {
                    if (escaped) { escaped = false; j++; continue; }
                    if (text[j] === '\\') { escaped = true; j++; continue; }
                    if (text[j] === '"') { j++; break; }
                    j++;
                }
                tokens.push({ type: T_STRING, value: text.substring(i + 1, j - 1), pos: i });
                i = j;
                continue;
            }
            // identifier / bare word / number
            if (/[a-zA-Z0-9_\-.\/~:+@!#$%^&*?]/.test(ch)) {
                var j2 = i;
                while (j2 < len && /[a-zA-Z0-9_\-.\/~:+@!#$%^&*?]/.test(text[j2])) j2++;
                tokens.push({ type: T_IDENT, value: text.substring(i, j2), pos: i });
                i = j2;
                continue;
            }
            // skip unknown
            i++;
        }
        return tokens;
    }

    // ── Keybind entry ──
    function Keybind(modifiers, key, action, rawAction, lineComment, category, filePath) {
        this.modifiers = modifiers;  // e.g. ["Mod", "Shift"]
        this.key = key;              // e.g. "Return"
        this.action = action;        // e.g. "spawn \"kitty\""
        this.rawAction = rawAction;  // full raw action text
        this.lineComment = lineComment || "";
        this.category = category || "General";
        this.filePath = filePath || "";
        this.conflicts = [];
    }

    // ── Parse a single key spec like "Mod+Shift+Return" ──
    function parseKeySpec(spec) {
        var parts = spec.split('+').map(function(s) { return s.trim(); }).filter(Boolean);
        if (parts.length === 0) return { modifiers: [], key: "" };
        return {
            modifiers: parts.slice(0, -1),
            key: parts[parts.length - 1]
        };
    }

    // ── Find config file paths ──
    function getConfigPaths() {
        var paths = [];
        var home = _getHome();
        // niri
        var niriMain = home + "/.config/niri/config.kdl";
        paths.push({ compositor: "niri", path: niriMain });
        // also check common include locations
        var niriCfg = home + "/.config/niri/cfg/";
        paths.push({ compositor: "niri", path: niriCfg + "keybinds.kdl", optional: true });
        paths.push({ compositor: "niri", path: niriCfg + "binds.kdl", optional: true });
        // hyprland
        paths.push({ compositor: "hyprland", path: home + "/.config/hypr/hyprland.conf" });
        paths.push({ compositor: "hyprland", path: home + "/.config/hypr/keybinds.conf", optional: true });
        return paths;
    }

    function _getHome() {
        // In QML, we'll use Qt.resolvedUrl or pass home from outside
        return "/root"; // placeholder, overridden by QML caller
    }

    // ── Resolve include paths ──
    function resolveIncludePath(includePath, currentFile) {
        if (includePath.startsWith("~/")) {
            includePath = _getHome() + includePath.substring(1);
        } else if (includePath.startsWith("./")) {
            var dir = currentFile.substring(0, currentFile.lastIndexOf('/'));
            includePath = dir + "/" + includePath.substring(2);
        } else if (!includePath.startsWith("/")) {
            var dir2 = currentFile.substring(0, currentFile.lastIndexOf('/'));
            includePath = dir2 + "/" + includePath;
        }
        return includePath;
    }

    // ── Parse niri keybinds from tokens ──
    function parseNiriKeybinds(tokens, filePath) {
        var results = [];
        var includes = [];
        var currentCategory = "General";
        var i = 0, len = tokens.length;

        // Look for includes
        while (i < len) {
            if (tokens[i].type === T_IDENT && tokens[i].value === 'include' &&
                i + 1 < len && tokens[i + 1].type === T_STRING) {
                includes.push(resolveIncludePath(tokens[i + 1].value, filePath));
                i += 2;
                continue;
            }
            i++;
        }

        // Find binds {} block
        i = 0;
        var inBinds = false, braceDepth = 0;
        var pendingComment = "";
        var pendingCategory = "";

        while (i < len) {
            var tok = tokens[i];

            // Track category comments: // #"Category Name"
            if (tok.type === T_LINECOMMENT) {
                var catMatch = tok.value.match(/^#\s*"?(.+?)"?\s*$/);
                if (catMatch) {
                    pendingCategory = catMatch[1];
                }
                pendingComment = tok.value;
                i++;
                continue;
            }

            if (tok.type === T_BLOCKCOMMENT) {
                pendingComment = tok.value;
                i++;
                continue;
            }

            // Detect binds block start
            if (!inBinds && tok.type === T_IDENT && tok.value === 'binds') {
                // Look ahead for {
                var j = i + 1;
                while (j < len && tokens[j].type === T_NEWLINE) j++;
                if (j < len && tokens[j].type === T_LBRACE) {
                    inBinds = true;
                    braceDepth = 1;
                    i = j + 1;
                    continue;
                }
            }

            if (inBinds) {
                if (tok.type === T_LBRACE) braceDepth++;
                if (tok.type === T_RBRACE) {
                    braceDepth--;
                    if (braceDepth === 0) { inBinds = false; i++; continue; }
                }

                // Parse a keybind entry: Mod+Key { action; }
                // or: allow-inhibiting=false { ... }
                if (tok.type === T_IDENT && braceDepth === 1) {
                    var spec = tok.value;

                    // Check for properties before the key spec
                    if (spec === 'allow-inhibiting' || spec === 'repeat' ||
                        spec === 'cooldown-ms') {
                        // Skip property = value
                        i++;
                        while (i < len && tokens[i].type !== T_NEWLINE &&
                               tokens[i].type !== T_LBRACE) i++;
                        // If followed by {, we need to skip the block
                        if (i < len && tokens[i].type === T_LBRACE) {
                            var skipDepth = 1;
                            i++;
                            while (i < len && skipDepth > 0) {
                                if (tokens[i].type === T_LBRACE) skipDepth++;
                                if (tokens[i].type === T_RBRACE) skipDepth--;
                                i++;
                            }
                        }
                        continue;
                    }

                    // Collect multi-part key spec (e.g. Mod+Shift+Return)
                    while (i + 1 < len && tokens[i + 1].type === T_IDENT &&
                           !tokens[i + 1].value.match(/^(spawn|spawn-sh|focus|move|close|toggle|set|center|reset|consume|expel|fullscreen|maximize|focus-monitor|move-column|move-window-to-monitor|focus-workspace|move-column-to-workspace|move-workspace-to-monitor|show-hotkey-overlay|screenshot|screenshot-screen|screenshot-window|power-off-monitors|open-with|none)$/)) {
                        // Could be part of key spec like Mod + + (unlikely) or a property
                        break;
                    }

                    var keySpec = parseKeySpec(spec);

                    // Look for { ... } block
                    var k = i + 1;
                    while (k < len && tokens[k].type === T_NEWLINE) k++;

                    if (k < len && tokens[k].type === T_LBRACE) {
                        // Collect action inside braces
                        var actionTokens = [];
                        var depth = 1;
                        k++;
                        var actionStart = k;
                        while (k < len && depth > 0) {
                            if (tokens[k].type === T_LBRACE) depth++;
                            if (tokens[k].type === T_RBRACE) { depth--; if (depth === 0) break; }
                            actionTokens.push(tokens[k]);
                            k++;
                        }
                        var rawAction = _reconstructAction(actionTokens);
                        var action = _simplifyAction(rawAction);

                        var category = pendingCategory || "General";
                        var comment = pendingComment;

                        results.push(new Keybind(
                            keySpec.modifiers, keySpec.key,
                            action, rawAction, comment, category, filePath
                        ));

                        pendingComment = "";
                        pendingCategory = "";
                        i = k + 1;
                        continue;
                    }

                    // Compact form: Mod+Key { action } without braces (single line)
                    // e.g. Mod+H focus-column-left;
                    if (k < len && tokens[k].type === T_IDENT) {
                        var singleActionTokens = [];
                        var m = k;
                        while (m < len && tokens[m].type !== T_NEWLINE &&
                               tokens[m].type !== T_LBRACE && tokens[m].type !== T_RBRACE) {
                            singleActionTokens.push(tokens[m]);
                            m++;
                        }
                        if (singleActionTokens.length > 0) {
                            var rawAction2 = _reconstructAction(singleActionTokens);
                            var action2 = _simplifyAction(rawAction2);
                            var category2 = pendingCategory || "General";

                            results.push(new Keybind(
                                keySpec.modifiers, keySpec.key,
                                action2, rawAction2, pendingComment, category2, filePath
                            ));

                            pendingComment = "";
                            pendingCategory = "";
                        }
                        i = m;
                        continue;
                    }
                }
            }

            i++;
        }

        return { keybinds: results, includes: includes };
    }

    // ── Reconstruct action text from tokens ──
    function _reconstructAction(tokens) {
        var parts = [];
        for (var i = 0; i < tokens.length; i++) {
            var t = tokens[i];
            if (t.type === T_STRING) {
                parts.push('"' + t.value + '"');
            } else if (t.type === T_IDENT) {
                parts.push(t.value);
            } else if (t.type === T_LBRACE) {
                parts.push('{');
            } else if (t.type === T_RBRACE) {
                parts.push('}');
            } else if (t.type === T_EQUALS) {
                parts.push('=');
            }
        }
        return parts.join(' ');
    }

    // ── Simplify action for display ──
    function _simplifyAction(raw) {
        // Remove outer whitespace
        var s = raw.trim();
        // Shorten common patterns
        s = s.replace(/^spawn-sh\s+/, '⚡ ');
        s = s.replace(/^spawn\s+/, '🚀 ');
        s = s.replace(/^focus-/, '→ ');
        s = s.replace(/^move-/, '↔ ');
        s = s.replace(/^toggle-/, '⟳ ');
        s = s.replace(/^close$/, '✕ Close');
        s = s.replace(/^fullscreen$/, '⛶ Fullscreen');
        s = s.replace(/^maximize$/, '⬜ Maximize');
        s = s.replace(/^center$/, '⊙ Center');
        s = s.replace(/^none$/, '⊘ None');
        return s;
    }

    // ── Detect conflicts ──
    function detectConflicts(keybinds) {
        var seen = {};
        for (var i = 0; i < keybinds.length; i++) {
            var kb = keybinds[i];
            var sig = kb.modifiers.sort().join('+') + '+' + kb.key;
            if (!seen[sig]) seen[sig] = [];
            seen[sig].push(i);
        }
        for (var sig in seen) {
            if (seen[sig].length > 1) {
                for (var j = 0; j < seen[sig].length; j++) {
                    var idx = seen[sig][j];
                    keybinds[idx].conflicts = seen[sig].filter(function(x) { return x !== idx; });
                }
            }
        }
        return keybinds;
    }

    // ── Parse Hyprland keybinds ──
    function parseHyprlandKeybinds(text, filePath) {
        var results = [];
        var includes = [];
        var lines = text.split('\n');
        var currentCategory = "General";

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();

            // source = path
            var srcMatch = line.match(/^source\s*=\s*(.+)$/);
            if (srcMatch) {
                var incPath = srcMatch[1].trim().replace(/^["']|["']$/g, '');
                includes.push(resolveIncludePath(incPath, filePath));
                continue;
            }

            // Category comment
            var catMatch = line.match(/^#\s*(.+)$/);
            if (catMatch) {
                var catText = catMatch[1].trim();
                if (catText.match(/^[A-Z\u4e00-\u9fff]/) && !catText.match(/^(TODO|FIXME|NOTE|HACK|XXX)/i)) {
                    currentCategory = catText;
                }
                continue;
            }

            // bind = MOD, KEY, dispatcher, params [comment]
            // bindel = ... (repeat)
            // bindl = ... (locked)
            var bindMatch = line.match(/^(bind|bindel|bindl|bindm)\s*=\s*(.+)$/);
            if (bindMatch) {
                var parts = bindMatch[2].split(',');
                if (parts.length >= 3) {
                    var mods = parts[0].trim().split(/\s+/).filter(Boolean);
                    var key = parts[1].trim();
                    var dispatcher = parts[2].trim();
                    var params = parts.slice(3).join(',').trim();

                    // Extract trailing comment
                    var comment = "";
                    var commentIdx = params.lastIndexOf('#');
                    if (commentIdx >= 0) {
                        comment = params.substring(commentIdx + 1).trim();
                        params = params.substring(0, commentIdx).trim();
                    }

                    var action = dispatcher;
                    if (params) action += ", " + params;

                    // Normalize mod names
                    var normMods = mods.map(function(m) {
                        if (m === 'SUPER' || m === '$mainMod') return 'Mod';
                        if (m === 'SHIFT') return 'Shift';
                        if (m === 'CTRL' || m === 'CONTROL') return 'Ctrl';
                        if (m === 'ALT') return 'Alt';
                        return m;
                    }).filter(function(m) { return m !== ''; });

                    results.push(new Keybind(
                        normMods, key, action, action, comment, currentCategory, filePath
                    ));
                }
            }
        }

        return { keybinds: results, includes: includes };
    }

    // ── Public API ──
    function parseConfig(text, filePath, compositor) {
        if (compositor === 'hyprland') {
            return parseHyprlandKeybinds(text, filePath);
        }
        // Default: niri (KDL)
        var tokens = tokenize(text);
        return parseNiriKeybinds(tokens, filePath);
    }

    function detectCompositor(configPath) {
        if (configPath.indexOf('hypr') >= 0) return 'hyprland';
        if (configPath.indexOf('niri') >= 0) return 'niri';
        return 'niri'; // default
    }

    // ── Key display formatting ──
    function formatModifiers(mods) {
        var symbols = {
            'Mod': '⌘',
            'Mod+': '⌘',
            'SUPER': '⌘',
            'Shift': '⇧',
            'Ctrl': '⌃',
            'Alt': '⌥'
        };
        return mods.map(function(m) { return symbols[m] || m; }).join(' ');
    }

    function formatKeySpec(mods, key) {
        var keySymbols = {
            'Return': '↵',
            'space': '␣',
            'Tab': '⇥',
            'BackSpace': '⌫',
            'Delete': '⌦',
            'Escape': 'Esc',
            'Up': '↑',
            'Down': '↓',
            'Left': '←',
            'Right': '→',
            'minus': '-',
            'equal': '=',
            'bracketleft': '[',
            'bracketright': ']',
            'grave': '`'
        };
        var displayKey = keySymbols[key] || key;
        var displayMods = formatModifiers(mods);
        return (displayMods ? displayMods + " " : "") + displayKey;
    }

    return {
        tokenize: tokenize,
        parseConfig: parseConfig,
        detectCompositor: detectCompositor,
        detectConflicts: detectConflicts,
        formatKeySpec: formatKeySpec,
        formatModifiers: formatModifiers,
        resolveIncludePath: resolveIncludePath,
        getConfigPaths: getConfigPaths,
        Keybind: Keybind
    };
})();
