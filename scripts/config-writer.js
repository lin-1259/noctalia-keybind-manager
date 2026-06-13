// Config Writer for niri/Hyprland keybinds
// Handles writing modified keybinds back to config files while preserving format

.pragma library

var ConfigWriter = (function() {
    "use strict";

    // ── Write a single niri keybind change back to the config file ──
    // Returns the modified file content, or null on failure
    function updateNiriKeybind(fileContent, oldKeybind, newMods, newKey, newAction, newComment) {
        var lines = fileContent.split('\n');
        var result = [];
        var i = 0;
        var inBinds = false;
        var braceDepth = 0;
        var found = false;

        // Build the old key spec string to search for
        var oldSpec = oldKeybind.modifiers.concat([oldKeybind.key]).join('+');
        // Escape for regex
        var escapedSpec = oldSpec.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

        while (i < lines.length) {
            var line = lines[i];
            var trimmed = line.trim();

            // Track binds block
            if (trimmed === 'binds {') {
                inBinds = true;
                braceDepth = 1;
                result.push(line);
                i++;
                continue;
            }

            if (inBinds) {
                // Count braces
                for (var c of trimmed) {
                    if (c === '{') braceDepth++;
                    if (c === '}') braceDepth--;
                }

                if (braceDepth === 0) {
                    inBinds = false;
                    result.push(line);
                    i++;
                    continue;
                }

                // Try to match the keybind line
                if (!found && trimmed.match(new RegExp('^' + escapedSpec + '\\s*\\{'))) {
                    found = true;

                    // Build new key spec
                    var newSpec = newMods.concat([newKey]).join('+');

                    // Build new action
                    var actionStr = newAction || 'none';

                    // Preserve indentation
                    var indent = line.match(/^(\s*)/)[1];

                    // Build new line
                    var newLine = indent + newSpec + ' { ' + actionStr + '; }';
                    if (newComment) {
                        newLine += ' // ' + newComment;
                    }

                    result.push(newLine);

                    // Skip old multi-line action if needed
                    if (trimmed.indexOf('}') < 0 || trimmed.lastIndexOf('{') > trimmed.lastIndexOf('}')) {
                        var depth = 0;
                        for (var ch of trimmed) {
                            if (ch === '{') depth++;
                            if (ch === '}') depth--;
                        }
                        while (depth > 0 && i + 1 < lines.length) {
                            i++;
                            var nextLine = lines[i].trim();
                            for (var ch2 of nextLine) {
                                if (ch2 === '{') depth++;
                                if (ch2 === '}') depth--;
                            }
                        }
                    }

                    i++;
                    continue;
                }
            }

            result.push(line);
            i++;
        }

        return found ? result.join('\n') : null;
    }

    // ── Delete a keybind from the config ──
    function deleteNiriKeybind(fileContent, keybind) {
        var lines = fileContent.split('\n');
        var result = [];
        var i = 0;
        var inBinds = false;
        var braceDepth = 0;

        var oldSpec = keybind.modifiers.concat([keybind.key]).join('+');
        var escapedSpec = oldSpec.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

        while (i < lines.length) {
            var line = lines[i];
            var trimmed = line.trim();

            if (trimmed === 'binds {') {
                inBinds = true;
                braceDepth = 1;
                result.push(line);
                i++;
                continue;
            }

            if (inBinds) {
                for (var c of trimmed) {
                    if (c === '{') braceDepth++;
                    if (c === '}') braceDepth--;
                }

                if (braceDepth === 0) {
                    inBinds = false;
                    result.push(line);
                    i++;
                    continue;
                }

                // Match and skip the keybind
                if (trimmed.match(new RegExp('^' + escapedSpec + '\\s*\\{'))) {
                    // Skip this line and any continuation
                    if (trimmed.indexOf('}') < 0 || trimmed.lastIndexOf('{') > trimmed.lastIndexOf('}')) {
                        var depth = 0;
                        for (var ch of trimmed) {
                            if (ch === '{') depth++;
                            if (ch === '}') depth--;
                        }
                        while (depth > 0 && i + 1 < lines.length) {
                            i++;
                            var nextLine = lines[i].trim();
                            for (var ch2 of nextLine) {
                                if (ch2 === '{') depth++;
                                if (ch2 === '}') depth--;
                            }
                        }
                    }
                    i++;
                    continue;
                }
            }

            result.push(line);
            i++;
        }

        return result.join('\n');
    }

    // ── Add a new keybind to the config ──
    function addNiriKeybind(fileContent, mods, key, action, comment, category) {
        var lines = fileContent.split('\n');
        var result = [];
        var i = 0;
        var inBinds = false;
        var braceDepth = 0;
        var lastBindLine = -1;
        var insertCategory = category || "General";

        // Find the last line in the binds block (before closing brace)
        while (i < lines.length) {
            var line = lines[i];
            var trimmed = line.trim();

            if (trimmed === 'binds {') {
                inBinds = true;
                braceDepth = 1;
                result.push(line);
                i++;
                continue;
            }

            if (inBinds) {
                for (var c of trimmed) {
                    if (c === '{') braceDepth++;
                    if (c === '}') braceDepth--;
                }

                if (braceDepth === 0) {
                    // Insert before closing brace
                    var indent = '    '; // default indent
                    if (result.length > 0) {
                        var match = result[result.length - 1].match(/^(\s*)/);
                        if (match) indent = match[1];
                    }

                    // Add category comment if needed
                    var categoryExists = result.some(function(l) {
                        return l.trim().match(new RegExp('^//#\\s*"?' + insertCategory));
                    });

                    if (!categoryExists && insertCategory !== "General") {
                        result.push('');
                        result.push(indent.substring(0, Math.max(0, indent.length - 4)) + '    // #"' + insertCategory + '"');
                    }

                    var spec = mods.concat([key]).join('+');
                    var newLine = indent + spec + ' { ' + action + '; }';
                    if (comment) newLine += ' // ' + comment;
                    result.push(newLine);

                    result.push(line); // closing brace
                    i++;
                    continue;
                }

                // Track indentation from actual binds
                if (trimmed.length > 0) {
                    var m = line.match(/^(\s*)/);
                    if (m) {
                        // just remember the indent
                    }
                }
            }

            result.push(line);
            i++;
        }

        return result.join('\n');
    }

    // ── Generic file update via pattern matching ──
    function updateKeybind(fileContent, oldKeybind, newMods, newKey, newAction, newComment, compositor) {
        if (compositor === 'hyprland') {
            // TODO: Hyprland support
            return null;
        }
        return updateNiriKeybind(fileContent, oldKeybind, newMods, newKey, newAction, newComment);
    }

    function deleteKeybind(fileContent, keybind, compositor) {
        if (compositor === 'hyprland') {
            return null;
        }
        return deleteNiriKeybind(fileContent, keybind);
    }

    function addKeybind(fileContent, mods, key, action, comment, category, compositor) {
        if (compositor === 'hyprland') {
            return null;
        }
        return addNiriKeybind(fileContent, mods, key, action, comment, category);
    }

    return {
        updateKeybind: updateKeybind,
        deleteKeybind: deleteKeybind,
        addKeybind: addKeybind,
        updateNiriKeybind: updateNiriKeybind,
        deleteNiriKeybind: deleteNiriKeybind,
        addNiriKeybind: addNiriKeybind
    };
})();
