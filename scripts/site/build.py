#!/usr/bin/env python3
"""Builds the Shanhai website (docs/) in Simplified Chinese (root) and English (en/).

The app is Chinese only, so the site has two languages. The template carries both inline
(<span lang="zh"> / <span lang="en">). Run: python3 scripts/site/build.py
"""
import datetime
import html
import json
import re
from pathlib import Path

# 语言按钮图标（和 Leaf、Nib 官网一致）
GLOBE_SVG = '<svg class="globe" viewBox="0 0 16 16" aria-hidden="true"><g fill="none" stroke="currentColor" stroke-width="1.2"><circle cx="8" cy="8" r="6.4"/><ellipse cx="8" cy="8" rx="2.8" ry="6.4"/><path d="M1.6 8h12.8M2.6 4.8h10.8M2.6 11.2h10.8"/></g></svg>'
CHEVRON_SVG = '<svg class="chevron" viewBox="0 0 10 10" aria-hidden="true"><path d="M2 3.8l3 3 3-3" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round"/></svg>'

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).parent
SITE = "https://chengffei.github.io/shanhai/"
VERSION = re.search(r"<key>CFBundleShortVersionString</key>\s*<string>([^<]+)</string>", (ROOT / "Shanhai/Info.plist").read_text()).group(1)
TODAY = datetime.date.today()
PAGES = {
    "zh": dict(dir="", html_lang="zh-Hans", og_locale="zh_CN", name="简体中文", other="en",
        title="山海 — 免费开源的 Mac 地球仪，点任何地方看它的历史风土",
        description="免费开源的原生 Mac 地球仪。点选全球 4468 个省级区，看简介、风土人情、历史大事和名人；四种风格、3D 地形、季风模拟；完全离线。",
        og_description="点一下，就知道那是哪里。免费开源的原生 Mac 地球仪，完全离线。",
        app_description="免费开源的 macOS 地球仪，可点选全球省级区查看简介、风土、历史与名人，含 3D 地形与季风模拟，完全离线。",
        updated=f"{TODAY.year} 年 {TODAY.month} 月 {TODAY.day} 日"),
    "en": dict(dir="en/", html_lang="en", og_locale="en_US", name="English", other="zh",
        title="Shanhai — A Free, Open-Source Globe for Mac (Chinese Interface)",
        description="A free, open-source native globe for Mac. Click any of 4,468 provinces to read about its customs, history and people. Four map styles, 3D terrain, monsoon simulation, fully offline. Chinese interface.",
        og_description="Click anywhere and learn where it is. A free, open-source native globe for Mac, fully offline.",
        app_description="A free, open-source macOS globe: click any province worldwide to read its overview, customs, history and notable people, with 3D terrain and a monsoon simulation. Chinese interface.",
        updated=f"{TODAY:%-d %B %Y}"),
}
for p in PAGES.values():
    p["url"] = SITE + p["dir"]
    p["base"] = "../" if p["dir"] else ""
    p["out"] = ROOT / "docs" / p["dir"] / "index.html"
SPAN = r'<span lang="{}">(.*?)</span>'


def localize(text, lang):
    other = PAGES[lang]["other"]
    text = re.sub(SPAN.format(other), "", text, flags=re.S)
    return re.sub(SPAN.format(lang), r"\1", text, flags=re.S)


def plain(s):
    return html.unescape(re.sub(r"<[^>]+>", "", s)).strip()


def head(lang, page, body):
    esc = lambda s: html.escape(s, quote=True)
    faq = [(plain(q), plain(a)) for q, a in re.findall(r"<details><summary>(.*?)</summary><p>(.*?)</p></details>", body, re.S)]
    app = {"@context": "https://schema.org", "@type": "SoftwareApplication", "name": "山海" if lang == "zh" else "Shanhai",
           "alternateName": "Shanhai" if lang == "zh" else "山海", "description": page["app_description"],
           "applicationCategory": "EducationalApplication", "operatingSystem": "macOS 26 or later", "softwareVersion": VERSION,
           "dateModified": TODAY.isoformat(), "inLanguage": "zh-Hans", "url": page["url"],
           "downloadUrl": "https://github.com/chengffei/shanhai/releases/latest", "screenshot": SITE + "political.jpg",
           "image": SITE + "images/icon.png", "license": "https://www.gnu.org/licenses/gpl-3.0.html", "isAccessibleForFree": True,
           "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD"},
           "author": {"@type": "Person", "name": "Felix", "url": "https://github.com/chengffei"},
           "publisher": {"@type": "Organization", "name": "Felix Atelier", "url": "https://chengffei.github.io/"},
           "codeRepository": "https://github.com/chengffei/shanhai"}
    faq_ld = {"@context": "https://schema.org", "@type": "FAQPage", "inLanguage": page["html_lang"],
              "mainEntity": [{"@type": "Question", "name": q, "acceptedAnswer": {"@type": "Answer", "text": a}} for q, a in faq]}
    ld = lambda d: '<script type="application/ld+json">\n' + json.dumps(d, ensure_ascii=False, indent=2) + "\n</script>"
    o = PAGES[page["other"]]
    return "\n".join([
        f"<title>{esc(page['title'])}</title>",
        f'<meta name="description" content="{esc(page["description"])}">',
        f'<link rel="canonical" href="{page["url"]}">',
        *[f'<link rel="alternate" hreflang="{p["html_lang"]}" href="{p["url"]}">' for p in PAGES.values()],
        f'<link rel="alternate" hreflang="x-default" href="{SITE}">',
        f'<link rel="alternate" type="text/plain" title="llms.txt" href="{SITE}llms.txt">',
        '<meta name="theme-color" content="#f4f6f8">', '<meta property="og:type" content="website">',
        '<meta property="og:site_name" content="山海 Shanhai">', f'<meta property="og:url" content="{page["url"]}">',
        f'<meta property="og:title" content="{esc(page["title"])}">', f'<meta property="og:description" content="{esc(page["og_description"])}">',
        f'<meta property="og:image" content="{SITE}images/og.png">', '<meta property="og:image:width" content="1200">', '<meta property="og:image:height" content="630">',
        f'<meta property="og:locale" content="{page["og_locale"]}">', f'<meta property="og:locale:alternate" content="{o["og_locale"]}">',
        '<meta name="twitter:card" content="summary_large_image">', f'<meta name="twitter:title" content="{esc(page["title"])}">',
        f'<meta name="twitter:description" content="{esc(page["og_description"])}">', f'<meta name="twitter:image" content="{SITE}images/og.png">',
        f'<link rel="icon" type="image/png" sizes="64x64" href="{page["base"]}images/favicon.png">',
        f'<link rel="apple-touch-icon" href="{page["base"]}images/apple-touch-icon.png">', ld(app), ld(faq_ld)])


def toggle(lang):
    o = PAGES[PAGES[lang]["other"]]
    href = "en/" if lang == "zh" else "../"
    return f'<a class="lang-toggle" href="{href}" hreflang="{o["html_lang"]}" lang="{o["html_lang"]}">{GLOBE_SVG}<span>{o["name"]}</span></a>'


def main():
    t = (HERE / "index.template.html").read_text()
    for lang, p in PAGES.items():
        body = localize(t, lang)
        body = (body.replace("{{HTML_LANG}}", p["html_lang"]).replace("{{BASE}}", p["base"]).replace("{{LANG_TOGGLE}}", toggle(lang))
                .replace("{{VERSION}}", VERSION).replace("{{UPDATED}}", TODAY.isoformat()).replace("{{UPDATED_L}}", p["updated"]))
        body = body.replace("{{HEAD}}", head(lang, p, body))
        assert "{{" not in body and "<span lang=" not in body, lang
        p["out"].parent.mkdir(parents=True, exist_ok=True)
        p["out"].write_text(body)
        print(f"{lang}: {p['out'].relative_to(ROOT)} ({len(body):,} chars)")
    links = "".join(f'\n    <xhtml:link rel="alternate" hreflang="{p["html_lang"]}" href="{p["url"]}"/>' for p in PAGES.values())
    urls = "".join(f"\n  <url>\n    <loc>{p['url']}</loc>\n    <lastmod>{TODAY.isoformat()}</lastmod>{links}\n  </url>" for p in PAGES.values())
    (ROOT / "docs/sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">' + urls + "\n</urlset>\n")
    print("sitemap: docs/sitemap.xml")


if __name__ == "__main__":
    main()
