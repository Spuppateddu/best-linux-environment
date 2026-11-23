#!/usr/bin/env bash
# ls_colors_to_yazi — turn LS_COLORS (stdin) into yazi's [filetype] rules (stdout),
# so yazi paints every file exactly as `ls` does. Source it, don't run it.
#
# Names, not hex: "blue" is the terminal's own palette slot, the same one `ls`
# uses, so both follow the terminal theme. Only what yazi can test is mapped:
# su/sg/ca/ow/mh/do have no yazi equivalent and fall back to the plain style.

ls_colors_to_yazi() {
    awk '
    function color(n,   names) {
        split("black red green yellow blue magenta cyan gray", names, " ")
        if (n < 8) return names[n + 1]
        split("darkgray lightred lightgreen lightyellow lightblue lightmagenta lightcyan white", names, " ")
        if (n < 16) return names[n - 7]
        return hex256(n)
    }
    # xterm 256-colour cube and grey ramp, for 38;5;N with N >= 16.
    function hex256(n,   r, g, b, lv) {
        if (n >= 232) { lv = 8 + (n - 232) * 10; return sprintf("#%02x%02x%02x", lv, lv, lv) }
        n -= 16; r = int(n / 36); g = int(n / 6) % 6; b = n % 6
        return sprintf("#%02x%02x%02x", r ? 55 + r * 40 : 0, g ? 55 + g * 40 : 0, b ? 55 + b * 40 : 0)
    }
    # SGR codes ("01;34") -> yazi style fields (fg = "blue", bold = true).
    function style(sgr,   c, k, i, n, out, fg, bg) {
        k = split(sgr, c, ";"); out = ""; fg = ""; bg = ""
        for (i = 1; i <= k; i++) {
            n = c[i] + 0
            if (n == 1) out = out ", bold = true"
            else if (n == 2) out = out ", dim = true"
            else if (n == 3) out = out ", italic = true"
            else if (n == 4) out = out ", underline = true"
            else if (n == 5 || n == 6) out = out ", blink = true"
            else if (n == 7) out = out ", reversed = true"
            else if (n >= 30 && n <= 37) fg = color(n - 30)
            else if (n >= 90 && n <= 97) fg = color(n - 82)
            else if (n >= 40 && n <= 47) bg = color(n - 40)
            else if (n >= 100 && n <= 107) bg = color(n - 92)
            else if ((n == 38 || n == 48) && c[i + 1] == 5) {
                if (n == 38) fg = color(c[i + 2] + 0); else bg = color(c[i + 2] + 0)
                i += 2
            } else if ((n == 38 || n == 48) && c[i + 1] == 2) {
                if (n == 38) fg = sprintf("#%02x%02x%02x", c[i + 2], c[i + 3], c[i + 4])
                else         bg = sprintf("#%02x%02x%02x", c[i + 2], c[i + 3], c[i + 4])
                i += 4
            }
        }
        if (bg != "") out = ", bg = \"" bg "\"" out
        if (fg != "") out = ", fg = \"" fg "\"" out
        return out
    }
    function rule(what, sgr,   s) {
        s = style(sgr)
        if (s != "") printf "  { %s%s },\n", what, s
    }
    {
        n = split($0, entries, ":")
        for (i = 1; i <= n; i++) {
            if (split(entries[i], kv, "=") != 2) continue
            # "*.tar", or a bare suffix like "*~": both are name endings.
            if (kv[1] ~ /^\*/) {
                ext = substr(kv[1], 2)
                if (!(kv[2] in group)) { order[++groups] = kv[2]; group[kv[2]] = ext }
                else group[kv[2]] = group[kv[2]] "," ext
            } else key[kv[1]] = kv[2]
        }
    }
    END {
        print "[filetype]"
        print "rules = ["
        # Same order ls decides in: the file type first, then the extension.
        if ("or" in key) rule("url = \"*\", is = \"orphan\"", key["or"])
        if ("ln" in key && key["ln"] != "target") rule("url = \"*\", is = \"link\"", key["ln"])
        # /tmp-style dirs are sticky AND other-writable (tw); yazi sees only sticky.
        if ("tw" in key) rule("url = \"*/\", is = \"sticky\"", key["tw"])
        else if ("st" in key) rule("url = \"*/\", is = \"sticky\"", key["st"])
        if ("di" in key) rule("url = \"*/\"", key["di"])
        if ("pi" in key) rule("url = \"*\", is = \"fifo\"", key["pi"])
        if ("so" in key) rule("url = \"*\", is = \"sock\"", key["so"])
        if ("bd" in key) rule("url = \"*\", is = \"block\"", key["bd"])
        if ("cd" in key) rule("url = \"*\", is = \"char\"", key["cd"])
        if ("ex" in key) rule("url = \"*\", is = \"exec\"", key["ex"])
        for (g = 1; g <= groups; g++) {
            sgr = order[g]
            if (index(group[sgr], ",")) rule("url = \"*{" group[sgr] "}\"", sgr)
            else rule("url = \"*" group[sgr] "\"", sgr)
        }
        if ("fi" in key) rule("url = \"*\"", key["fi"])
        print "]"
    }
    '
}
