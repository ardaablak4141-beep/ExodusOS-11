#!/usr/bin/env python3
"""Kurulum sihirbazının dil/bölge/klavye/saat dilimi tablolarını üretir -> installer/locales.h

Görüntü dili: ISO'da olan diller doğrudan kurulur; olmayanlar ilk açılışta internetten indirilir
(Install-Language). Bölge seçilince klavye ve saat dilimi önerilir; kullanıcı değiştirebilir.
Latin olmayan klavyelerde ikinci düzen olarak ABD eklenir (kullanıcı adı/şifre yazılabilsin).
"""
from pathlib import Path

# Görüntü dilleri: (etiket, kendi dilindeki adı). CJK/Tay yazı tipleri kurulum ortamında yok: İngilizce ad.
LANGS = [
    ("tr-TR", "Türkçe"), ("en-US", "English (United States)"), ("en-GB", "English (United Kingdom)"),
    ("de-DE", "Deutsch"), ("fr-FR", "Français"), ("fr-CA", "Français (Canada)"), ("es-ES", "Español (España)"),
    ("es-MX", "Español (México)"), ("it-IT", "Italiano"), ("pt-BR", "Português (Brasil)"),
    ("pt-PT", "Português (Portugal)"), ("nl-NL", "Nederlands"), ("pl-PL", "Polski"), ("cs-CZ", "Čeština"),
    ("sk-SK", "Slovenčina"), ("hu-HU", "Magyar"), ("ro-RO", "Română"), ("bg-BG", "Български"),
    ("el-GR", "Ελληνικά"), ("ru-RU", "Русский"), ("uk-UA", "Українська"), ("sv-SE", "Svenska"),
    ("nb-NO", "Norsk bokmål"), ("da-DK", "Dansk"), ("fi-FI", "Suomi"), ("et-EE", "Eesti"),
    ("lv-LV", "Latviešu"), ("lt-LT", "Lietuvių"), ("hr-HR", "Hrvatski"), ("sr-Latn-RS", "Srpski"),
    ("sl-SI", "Slovenščina"), ("ar-SA", "العربية"), ("he-IL", "עברית"),
    ("ja-JP", "Japanese"), ("ko-KR", "Korean"), ("zh-CN", "Chinese (Simplified)"), ("zh-TW", "Chinese (Traditional)"),
    ("th-TH", "Thai"),
]

# Klavyeler: (anahtar, InputLocale, Türkçe ad, İngilizce ad)
KBS = [
    ("tr-q", "041f:0000041f", "Türkçe Q", "Turkish Q"),
    ("tr-f", "041f:0001041f", "Türkçe F", "Turkish F"),
    ("us", "0409:00000409", "İngilizce (ABD)", "English (US)"),
    ("us-intl", "0409:00020409", "İngilizce (ABD, Uluslararası)", "English (US International)"),
    ("uk", "0809:00000809", "İngilizce (Birleşik Krallık)", "English (United Kingdom)"),
    ("de", "0407:00000407", "Almanca", "German"),
    ("de-ch", "0807:00000807", "Almanca (İsviçre)", "German (Switzerland)"),
    ("fr", "040c:0000040c", "Fransızca", "French"),
    ("fr-be", "080c:0000080c", "Fransızca (Belçika)", "French (Belgium)"),
    ("fr-ca", "0c0c:00001009", "Fransızca (Kanada)", "French (Canada)"),
    ("es", "0c0a:0000040a", "İspanyolca", "Spanish"),
    ("es-la", "080a:0000080a", "İspanyolca (Latin Amerika)", "Spanish (Latin America)"),
    ("it", "0410:00000410", "İtalyanca", "Italian"),
    ("pt", "0816:00000816", "Portekizce", "Portuguese"),
    ("pt-br", "0416:00000416", "Portekizce (Brezilya ABNT2)", "Portuguese (Brazil ABNT2)"),
    ("nl", "0413:00020409", "Hollandaca (ABD Uluslararası)", "Dutch (US International)"),
    ("be", "0813:00000813", "Belçika (Hollandaca)", "Belgian (Dutch)"),
    ("pl", "0415:00000415", "Lehçe (Programcı)", "Polish (Programmers)"),
    ("cs", "0405:00000405", "Çekçe", "Czech"),
    ("sk", "041b:0000041b", "Slovakça", "Slovak"),
    ("hu", "040e:0000040e", "Macarca", "Hungarian"),
    ("ro", "0418:00010418", "Rumence (Standart)", "Romanian (Standard)"),
    ("bg", "0402:00030402", "Bulgarca", "Bulgarian"),
    ("el", "0408:00000408", "Yunanca", "Greek"),
    ("ru", "0419:00000419", "Rusça", "Russian"),
    ("uk-ua", "0422:00020422", "Ukraynaca (Genişletilmiş)", "Ukrainian (Enhanced)"),
    ("az", "042c:0000042c", "Azerbaycan Türkçesi (Latin)", "Azerbaijani (Latin)"),
    ("kk", "043f:0000043f", "Kazakça", "Kazakh"),
    ("ka", "0437:00000437", "Gürcüce", "Georgian"),
    ("sv", "041d:0000041d", "İsveççe", "Swedish"),
    ("no", "0414:00000414", "Norveççe", "Norwegian"),
    ("da", "0406:00000406", "Danca", "Danish"),
    ("fi", "040b:0000040b", "Fince", "Finnish"),
    ("et", "0425:00000425", "Estonca", "Estonian"),
    ("lv", "0426:00020426", "Letonca (QWERTY)", "Latvian (QWERTY)"),
    ("lt", "0427:00010427", "Litvanca", "Lithuanian"),
    ("hr", "041a:0000041a", "Hırvatça", "Croatian"),
    ("sr", "241a:0000081a", "Sırpça (Latin)", "Serbian (Latin)"),
    ("sl", "0424:00000424", "Slovence", "Slovenian"),
    ("ar", "0401:00000401", "Arapça (101)", "Arabic (101)"),
    ("he", "040d:0002040d", "İbranice (Standart)", "Hebrew (Standard)"),
    ("fa", "0429:00000429", "Farsça", "Persian"),
    ("ja", "0411:00000411", "Japonca", "Japanese"),
    ("ko", "0412:00000412", "Korece", "Korean"),
    ("zh", "0804:00000804", "Çince (Basitleştirilmiş, ABD düzeni)", "Chinese (Simplified, US layout)"),
    ("th", "041e:0000041e", "Tayca (Kedmanee)", "Thai (Kedmanee)"),
]
NON_LATIN = {"bg", "el", "ru", "uk-ua", "kk", "ka", "ar", "he", "fa", "th"}

# Saat dilimleri: (Windows kimliği, görünen ad)
TZS = [
    ("Hawaiian Standard Time", "(UTC-10:00) Hawaii"),
    ("Alaskan Standard Time", "(UTC-09:00) Alaska"),
    ("Pacific Standard Time", "(UTC-08:00) Los Angeles, Vancouver"),
    ("Mountain Standard Time", "(UTC-07:00) Denver, Calgary"),
    ("Central Standard Time", "(UTC-06:00) Chicago, Winnipeg"),
    ("Central Standard Time (Mexico)", "(UTC-06:00) Mexico City"),
    ("Eastern Standard Time", "(UTC-05:00) New York, Toronto"),
    ("SA Pacific Standard Time", "(UTC-05:00) Bogotá, Lima"),
    ("Atlantic Standard Time", "(UTC-04:00) Halifax"),
    ("E. South America Standard Time", "(UTC-03:00) São Paulo, Brasília"),
    ("Argentina Standard Time", "(UTC-03:00) Buenos Aires"),
    ("UTC", "(UTC) Coordinated Universal Time"),
    ("GMT Standard Time", "(UTC+00:00) London, Dublin, Lisbon"),
    ("W. Europe Standard Time", "(UTC+01:00) Berlin, Amsterdam, Rome, Vienna, Stockholm"),
    ("Romance Standard Time", "(UTC+01:00) Paris, Madrid, Brussels, Copenhagen"),
    ("Central Europe Standard Time", "(UTC+01:00) Prague, Budapest, Belgrade, Ljubljana"),
    ("Central European Standard Time", "(UTC+01:00) Warsaw, Zagreb, Sarajevo"),
    ("W. Central Africa Standard Time", "(UTC+01:00) Lagos, Algiers"),
    ("GTB Standard Time", "(UTC+02:00) Athens, Bucharest"),
    ("FLE Standard Time", "(UTC+02:00) Helsinki, Kyiv, Sofia, Riga, Vilnius, Tallinn"),
    ("Israel Standard Time", "(UTC+02:00) Jerusalem"),
    ("Egypt Standard Time", "(UTC+02:00) Cairo"),
    ("South Africa Standard Time", "(UTC+02:00) Johannesburg"),
    ("Turkey Standard Time", "(UTC+03:00) İstanbul"),
    ("Russian Standard Time", "(UTC+03:00) Moscow, St. Petersburg"),
    ("Arab Standard Time", "(UTC+03:00) Riyadh, Kuwait"),
    ("Arabic Standard Time", "(UTC+03:00) Baghdad"),
    ("Iran Standard Time", "(UTC+03:30) Tehran"),
    ("Arabian Standard Time", "(UTC+04:00) Dubai, Muscat"),
    ("Azerbaijan Standard Time", "(UTC+04:00) Baku"),
    ("Georgian Standard Time", "(UTC+04:00) Tbilisi"),
    ("West Asia Standard Time", "(UTC+05:00) Tashkent, Astana"),
    ("Pakistan Standard Time", "(UTC+05:00) Islamabad, Karachi"),
    ("India Standard Time", "(UTC+05:30) New Delhi, Mumbai"),
    ("SE Asia Standard Time", "(UTC+07:00) Bangkok, Hanoi, Jakarta"),
    ("China Standard Time", "(UTC+08:00) Beijing, Hong Kong"),
    ("Singapore Standard Time", "(UTC+08:00) Singapore, Kuala Lumpur"),
    ("Taipei Standard Time", "(UTC+08:00) Taipei"),
    ("Tokyo Standard Time", "(UTC+09:00) Tokyo"),
    ("Korea Standard Time", "(UTC+09:00) Seoul"),
    ("AUS Eastern Standard Time", "(UTC+10:00) Sydney, Melbourne"),
    ("New Zealand Standard Time", "(UTC+12:00) Auckland"),
]

# Bölge biçimleri: (etiket, ad, klavye, saat dilimi)
REGIONS = [
    ("tr-TR", "Türkçe (Türkiye)", "tr-q", "Turkey Standard Time"),
    ("en-US", "English (United States)", "us", "Eastern Standard Time"),
    ("en-GB", "English (United Kingdom)", "uk", "GMT Standard Time"),
    ("en-CA", "English (Canada)", "us", "Eastern Standard Time"),
    ("en-AU", "English (Australia)", "us", "AUS Eastern Standard Time"),
    ("en-IE", "English (Ireland)", "uk", "GMT Standard Time"),
    ("en-IN", "English (India)", "us", "India Standard Time"),
    ("en-ZA", "English (South Africa)", "us", "South Africa Standard Time"),
    ("de-DE", "Deutsch (Deutschland)", "de", "W. Europe Standard Time"),
    ("de-AT", "Deutsch (Österreich)", "de", "W. Europe Standard Time"),
    ("de-CH", "Deutsch (Schweiz)", "de-ch", "W. Europe Standard Time"),
    ("fr-FR", "Français (France)", "fr", "Romance Standard Time"),
    ("fr-BE", "Français (Belgique)", "fr-be", "Romance Standard Time"),
    ("fr-CA", "Français (Canada)", "fr-ca", "Eastern Standard Time"),
    ("fr-CH", "Français (Suisse)", "de-ch", "W. Europe Standard Time"),
    ("nl-NL", "Nederlands (Nederland)", "nl", "W. Europe Standard Time"),
    ("nl-BE", "Nederlands (België)", "be", "Romance Standard Time"),
    ("es-ES", "Español (España)", "es", "Romance Standard Time"),
    ("es-MX", "Español (México)", "es-la", "Central Standard Time (Mexico)"),
    ("es-AR", "Español (Argentina)", "es-la", "Argentina Standard Time"),
    ("es-CO", "Español (Colombia)", "es-la", "SA Pacific Standard Time"),
    ("it-IT", "Italiano (Italia)", "it", "W. Europe Standard Time"),
    ("pt-BR", "Português (Brasil)", "pt-br", "E. South America Standard Time"),
    ("pt-PT", "Português (Portugal)", "pt", "GMT Standard Time"),
    ("pl-PL", "Polski (Polska)", "pl", "Central European Standard Time"),
    ("cs-CZ", "Čeština (Česko)", "cs", "Central Europe Standard Time"),
    ("sk-SK", "Slovenčina (Slovensko)", "sk", "Central Europe Standard Time"),
    ("hu-HU", "Magyar (Magyarország)", "hu", "Central Europe Standard Time"),
    ("ro-RO", "Română (România)", "ro", "GTB Standard Time"),
    ("bg-BG", "Български (България)", "bg", "FLE Standard Time"),
    ("el-GR", "Ελληνικά (Ελλάδα)", "el", "GTB Standard Time"),
    ("ru-RU", "Русский (Россия)", "ru", "Russian Standard Time"),
    ("uk-UA", "Українська (Україна)", "uk-ua", "FLE Standard Time"),
    ("az-Latn-AZ", "Azərbaycan dili (Azərbaycan)", "az", "Azerbaijan Standard Time"),
    ("kk-KZ", "Қазақ тілі (Қазақстан)", "kk", "West Asia Standard Time"),
    ("ka-GE", "Georgian (Georgia)", "ka", "Georgian Standard Time"),
    ("sv-SE", "Svenska (Sverige)", "sv", "W. Europe Standard Time"),
    ("nb-NO", "Norsk bokmål (Norge)", "no", "W. Europe Standard Time"),
    ("da-DK", "Dansk (Danmark)", "da", "Romance Standard Time"),
    ("fi-FI", "Suomi (Suomi)", "fi", "FLE Standard Time"),
    ("et-EE", "Eesti (Eesti)", "et", "FLE Standard Time"),
    ("lv-LV", "Latviešu (Latvija)", "lv", "FLE Standard Time"),
    ("lt-LT", "Lietuvių (Lietuva)", "lt", "FLE Standard Time"),
    ("hr-HR", "Hrvatski (Hrvatska)", "hr", "Central European Standard Time"),
    ("sr-Latn-RS", "Srpski (Srbija)", "sr", "Central Europe Standard Time"),
    ("sl-SI", "Slovenščina (Slovenija)", "sl", "Central Europe Standard Time"),
    ("ar-SA", "العربية (السعودية)", "ar", "Arab Standard Time"),
    ("ar-AE", "العربية (الإمارات)", "ar", "Arabian Standard Time"),
    ("ar-EG", "العربية (مصر)", "ar", "Egypt Standard Time"),
    ("he-IL", "עברית (ישראל)", "he", "Israel Standard Time"),
    ("fa-IR", "Persian (Iran)", "fa", "Iran Standard Time"),
    ("ja-JP", "Japanese (Japan)", "ja", "Tokyo Standard Time"),
    ("ko-KR", "Korean (Korea)", "ko", "Korea Standard Time"),
    ("zh-CN", "Chinese (China)", "zh", "China Standard Time"),
    ("zh-TW", "Chinese (Taiwan)", "us", "Taipei Standard Time"),
    ("th-TH", "Thai (Thailand)", "th", "SE Asia Standard Time"),
    ("id-ID", "Bahasa Indonesia (Indonesia)", "us", "SE Asia Standard Time"),
    ("ms-MY", "Bahasa Melayu (Malaysia)", "us", "Singapore Standard Time"),
    ("vi-VN", "Tiếng Việt (Việt Nam)", "us", "SE Asia Standard Time"),
]


def c(s):
    return 'L"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    kb_idx = {k[0]: i for i, k in enumerate(KBS)}
    tz_idx = {t[0]: i for i, t in enumerate(TZS)}
    reg_tags = {r[0] for r in REGIONS}
    for tag, _ in LANGS:
        assert tag in reg_tags, f"görüntü dili {tag} için bölge yok"
    out = ["/* make-locales.py tarafından üretildi; elle düzenlemeyin. */",
           "typedef struct { const WCHAR *tag, *name; } LangItem;",
           "typedef struct { const WCHAR *tag, *name; int kb, tz; } RegionItem;",
           "typedef struct { const WCHAR *id, *tr, *en; } KbItem;",
           "typedef struct { const WCHAR *id, *name; } TzItem;",
           "static const LangItem g_langs[] = {"]
    out += [f"    {{{c(t)}, {c(n)}}}," for t, n in LANGS] + ["};", "static const KbItem g_kbs[] = {"]
    for key, il, tr, en in KBS:
        if key in NON_LATIN:
            il += ";0409:00000409"
        out.append(f"    {{{c(il)}, {c(tr)}, {c(en)}}},")
    out += ["};", "static const TzItem g_tzs[] = {"]
    out += [f"    {{{c(i)}, {c(n)}}}," for i, n in TZS] + ["};", "static const RegionItem g_regions[] = {"]
    for tag, name, kb, tz in REGIONS:
        out.append(f"    {{{c(tag)}, {c(name)}, {kb_idx[kb]}, {tz_idx[tz]}}},")
    out += ["};",
            "#define N_LANGS ((int)(sizeof g_langs / sizeof *g_langs))",
            "#define N_KBS ((int)(sizeof g_kbs / sizeof *g_kbs))",
            "#define N_TZS ((int)(sizeof g_tzs / sizeof *g_tzs))",
            "#define N_REGIONS ((int)(sizeof g_regions / sizeof *g_regions))", ""]
    p = Path(__file__).with_name("locales.h")
    p.write_text("\n".join(out), encoding="utf-8")
    print(p, len(LANGS), "dil,", len(REGIONS), "bölge,", len(KBS), "klavye,", len(TZS), "saat dilimi")


if __name__ == "__main__":
    main()
