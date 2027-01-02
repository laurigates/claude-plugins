// Validate the input, derive every name a pack needs from its repo name, and
// keep the source and test file that fits the pack's shape.

fn is_ascii_alnum(ch) {
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".contains(ch)
}

// Trim, and collapse each run of spaces and tabs to one space.
fn squeeze(text) {
    let out = "";
    for ch in text {
        if ch == ' ' || ch == '\t' {
            if out != "" && !out.ends_with(" ") { out += " "; }
        } else {
            out += ch;
        }
    }
    if out.ends_with(" ") { out = out.sub_string(0, out.len - 1); }
    out
}

fn strip_end(text, chars) {
    while text != "" && chars.contains(text[text.len - 1]) {
        text = text.sub_string(0, text.len - 1);
    }
    text
}

fn capitalise(word) {
    if word == "" { return ""; }
    word.sub_string(0, 1).to_upper() + word.sub_string(1)
}

// SVG is XML: a bare `&` or `<` in the display name is not well-formed.
fn xml(text) {
    let out = "";
    for ch in text {
        out += switch ch { '&' => "&amp;", '<' => "&lt;", '>' => "&gt;", _ => "" + ch };
    }
    out
}

// ---- names ------------------------------------------------------------------

let name = variable::get("project-name");
let previous = '-';
for ch in name {
    let ok = "abcdefghijklmnopqrstuvwxyz0123456789-".contains(ch);
    if !ok || (ch == '-' && previous == '-') {
        abort("pack name '" + name + "' must be lowercase kebab-case, e.g. comfyui-touch-numeric: it is the repo name and part of the served URL");
    }
    previous = ch;
}
if previous == '-' || "0123456789".contains(name[0]) {
    abort("pack name '" + name + "' must start with a letter and must not end with a hyphen");
}

let short = name;
if name.starts_with("comfyui-") {
    short = name.sub_string(8);
} else {
    print("warning: pack name '" + name + "' does not start with 'comfyui-'");
}
variable::set("short_name", short);

let py_module = short;
py_module.replace("-", "_");
variable::set("py_module", py_module);

let ext_const = "";
for part in short.split("-") {
    ext_const += if ext_const == "" { part } else { capitalise(part) };
}
variable::set("ext_const", ext_const);

// ---- free text --------------------------------------------------------------

for key in ["display_name", "description", "tagline", "author_name", "widgets"] {
    if variable::get(key).contains("${") {
        abort(key + " must not contain '${': it is written into a TypeScript template literal");
    }
}

let display = variable::get("display_name");
variable::set("display_xml", xml(display));

// An identifier valid in Python and TypeScript, and the placeholder icon letter.
let identifier = "";
let word = "";
let initial = "";
for ch in display + " " {
    if initial == "" && (is_ascii_alnum(ch) || ch.to_int() > 191) {
        initial = ("" + ch).to_upper();
    }
    if is_ascii_alnum(ch) {
        word += ch;
    } else if ch != '\'' {
        identifier += capitalise(word);
        word = "";
    }
}
if identifier == "" || "0123456789".contains(identifier[0]) { identifier = "Pack" + identifier; }
if initial == "" { initial = "C"; }
variable::set("display_identifier", identifier);
variable::set("initial_xml", xml(initial));

// The banner draws the tagline at 44px from x=340 on a 1344px canvas, so about
// 46 characters fit. The whole description would run off the right edge, which
// nobody sees until the PNG is rendered: take its first clause, cut at a word.
let max_tagline = 46;
let tagline = squeeze(variable::get("tagline"));
if tagline != "" {
    if tagline.len > max_tagline {
        print("warning: tagline is " + tagline.len + " characters; over " + max_tagline + " it overflows the banner");
    }
} else {
    tagline = squeeze(variable::get("description"));
    for separator in ["—", " - ", ". ", ": ", "; "] {
        let head = squeeze(tagline.split(separator)[0]);
        if head != tagline {
            tagline = head;
            break;
        }
    }
    tagline = strip_end(tagline, " .");
    if tagline.len > max_tagline {
        let cut = tagline.sub_string(0, max_tagline);
        let words = cut.split(" ");
        if words.len > 1 { cut = cut.sub_string(0, max_tagline - words[words.len - 1].len - 1); }
        tagline = strip_end(cut, " ,;:-");
        print("warning: the description's first clause overflows the banner; using the tagline '" + tagline + "'. Set tagline for a better one");
    }
}
variable::set("tagline_xml", xml(tagline));

// ---- shape ------------------------------------------------------------------

let variant = variable::get("variant");
let modal = variant == "frontend" || variant == "backend";

let names = [];
for item in variable::get("widgets").split(",") {
    let widget = squeeze(item);
    if widget != "" { names.push(widget); }
}
if !modal && names.len > 0 {
    print("warning: a " + variant + " pack hooks no widgets; ignoring widgets");
}

// A modal pack with no target widgets has nothing to intercept, so it gets a
// modal opened from the app chrome instead (#1806).
let shape = if !modal { variant } else if names.len > 0 { "widget" } else { "standalone" };
variable::set("shape", shape);
variable::set("modal", if modal { "yes" } else { "no" });

let widget_set = "";
for widget in names {
    if widget_set != "" { widget_set += ", "; }
    widget_set += "\"" + widget + "\"";
}
variable::set("widget_set", widget_set);
variable::set("first_widget", if names.len > 0 { names[0] } else { "" });

for candidate in ["widget", "standalone", "gesture", "shim"] {
    let source = "src/index." + candidate + ".ts";
    let test = "tests/js/index." + candidate + ".test.js";
    if candidate == shape {
        file::rename(source, "src/index.ts");
        file::rename(test, "tests/js/index.test.js");
    } else {
        file::delete(source);
        file::delete(test);
    }
}
let loader = if variant == "backend" { "backend" } else { "frontend" };
file::rename("__init__." + loader + ".py", "__init__.py");
file::delete("__init__." + if loader == "backend" { "frontend" } else { "backend" } + ".py");

// ---- accent -----------------------------------------------------------------

// Glyph colour encodes the pack's sub-family (comfy-registry-lifecycle, "Icon
// design system"), and icon.svg and banner.svg must carry the same one. Only
// the accents vary: tile gradient, stroke, backdrop and wordmark are neutral.
// scripts/check-fleet-drift.py reads the two accent_glyph colours from here.
let info = variable::get("subfamily") == "info";
variable::set("accent_glyph", if info { "#6ba6ff" } else { "#ffb02e" });
variable::set("accent_glow", if info { "#0a84ff" } else { "#ff8a00" });
variable::set("accent_glow_edge", if info { "#0a4a8f" } else { "#b85e00" });
variable::set("accent_sweep", if info { "#4d9bff" } else { "#ff9a1f" });
variable::set("accent_web", if info { "#8fc0ff" } else { "#ffb86b" });
variable::set("accent_dots", if info { "#b3d4ff" } else { "#ffce8a" });

// ---- dates ------------------------------------------------------------------

// `system::date()` is UTC. `variable::set` takes strings only, hence the `"" +`.
let now = system::date();
variable::set("copyright_year", "" + now.year);
let month = if now.month < 10 { "0" + now.month } else { "" + now.month };
let day = if now.day < 10 { "0" + now.day } else { "" + now.day };
variable::set("today", "" + now.year + "-" + month + "-" + day);
