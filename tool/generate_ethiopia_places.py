#!/usr/bin/env python3
"""Generate assets/data/ethiopia_regions_cities.json from curated place lists."""
import json
import pathlib

OTHER = "Other (specify below)"

# Canonical region order (official + chartered cities first).
REGIONS = [
    "Addis Ababa",
    "Dire Dawa",
    "Afar",
    "Amhara",
    "Benishangul-Gumuz",
    "Central Ethiopia",
    "Gambela",
    "Harari",
    "Oromia",
    "Sidama",
    "Somali",
    "South Ethiopia",
    "SNNPR",
    "South West Ethiopia Peoples' Region",
    "Tigray",
]

# Regional seats / sensible form default (shown first in each list).
CAPITALS = {
    "Addis Ababa": "Addis Ababa",
    "Dire Dawa": "Dire Dawa",
    "Afar": "Semera",
    "Amhara": "Bahir Dar",
    "Benishangul-Gumuz": "Assosa",
    "Central Ethiopia": "Hosaena",
    "Gambela": "Gambela",
    "Harari": "Harar",
    "Oromia": "Adama",
    "Sidama": "Hawassa",
    "Somali": "Jijiga",
    "South Ethiopia": "Wolaita Sodo",
    "SNNPR": "Hawassa",
    "South West Ethiopia Peoples' Region": "Bonga",
    "Tigray": "Mekelle",
}

# Major towns / zone seats / frequently used names (English). Merge & dedupe per region.
RAW = {
    "Addis Ababa": [
        "Addis Ababa",
        "Addis Ketema",
        "Akaky Kaliti",
        "Arada",
        "Bole",
        "Gullele",
        "Kirkos",
        "Kolfe Keranio",
        "Lideta",
        "Nifas Silk-Lafto",
        "Yeka",
    ],
    "Dire Dawa": ["Dire Dawa"],
    "Afar": [
        "Semera", "Awash", "Asaita", "Dubti", "Gewane", "Abala", "Afambo", "Aysaita",
        "Bati", "Bidu", "Chifra", "Dalifage", "Dallol", "Diche Oto", "Dulecha", "Elidar",
        "Erebti", "Ewa", "Gewane", "Hadale'ela", "Hadar", "Judaytu", "Kori", "Kubati",
        "Logiya", "Mille", "Modait", "Shewa Robit", "Telalak", "Teru", "Yalo", "Berhale",
        "Eli Dar", "Gigolo", "Samara", "Abala", "Adaytu", "Danshe", "Koneba",
    ],
    "Amhara": [
        "Bahir Dar", "Gondar", "Dessie", "Debre Markos", "Debre Birhan", "Woldiya",
        "Kombolcha", "Debre Tabor", "Lalibela", "Finote Selam", "Injibara", "Debark",
        "Wereta", "Mekane Selam", "Kobo", "Sekota", "Weldiya", "Addis Zemen",
        "Bure", "Dangila", "Durbete", "Feres Bet", "Gasay", "Goncha", "Haik",
        "Hayk", "Kemise", "Kutaber", "Mersa", "Wogera", "Estayish", "Filakit Geregera",
        "Nefas Mewcha", "Debark", "Delanta", "Denbecha", "Fereweyni", "Hamus Gebeya",
        "Yechila", "Simada", "Ebenat", "Mekenzel", "Debresina", "Shewa Robit",
    ],
    "Benishangul-Gumuz": [
        "Assosa", "Gilgil Beles", "Bulen", "Mankush", "Dangur", "Dibate", "Kamashi",
        "Kurmuk", "Mandi", "Sherkole", "Homosha", "Guba", "Mao Komo", "Ura", "Wenbera",
        "Debre Abay", "Dibate", "Pawe",
    ],
    "Central Ethiopia": [
        "Hosaena", "Butajira", "Welkite", "Endibir", "Jido", "Kembata Tembaro",
        "Gubre", "Bonosha", "Durame", "Wacha", "Wolkite", "Halaba Kulito",
    ],
    "Gambela": [
        "Gambela", "Itang", "Abobo", "Akobo", "Dimma", "Etang", "Gog", "Jikawo",
        "Lare", "Makuey", "Wantawo", "Tergol", "Dima", "Matarka",
    ],
    "Harari": [
        "Harar", "Adele", "Dire Teyara", "Erer", "Funyan Bira", "Shenkor",
        "Fethe Mille", "Sofi",
    ],
    "Oromia": [
        "Adama", "Jimma", "Nekemte", "Shashamane", "Asella", "Bishoftu", "Ambo",
        "Gimbi", "Chiro", "Metu", "Dodola", "Goba", "Negele Borana", "Yabelo",
        "Ziway", "Sebeta", "Mojo", "Waliso", "Burayu", "Dukem", "Aseko", "Awash",
        "Bedele", "Bekoji", "Bule Hora", "Bore", "Fiche", "Ginchi", "Holeta",
        "Huruta", "Kibre Mengist", "Mendi", "Metehara", "Moyale", "Nazret",
        "Robe Bale", "Shambu", "Ticho", "Tulu Bolo", "Welkite", "Ejere", "Holota",
        "Adaba", "Agarfa", "Arsi Negele", "Boset", "Bulbula", "Chelenko", "Chiro",
        "Dambi Dolo", "Darimu", "Debunshe", "Deder", "Elemaya", "Elfeta", "Fentale",
        "Ginde Beret", "Goro Dola", "Guder", "Haromaya", "Ilku Boru", "Inango", "Itaya",
        "Kuyu", "Lemu", "Limu Genet", "Meki", "Mieso", "Negelle", "Robe", "Sirinka",
        "Sululta", "Tulu Dimtu", "Welenchiti", "Wonji", "Yayu", "Abomsa", "Adelle",
        "Adulala", "Akaki", "Aleltu", "Asabot", "Bofo", "Chinaksen", "Gebre Guracha",
        "Gende Kore", "Gutum Dima", "Heto", "Ijaji", "Kersa", "Kore", "Kulito",
        "Negash", "Nole Kaba", "Rophi", "Sibu Sire", "Siraro", "Sof Omer", "Tokkoff",
        "Urga", "Wachu", "Watar", "Werder Guyatu", "Yebu", "Zway",         "Bako", "Bako Tusie",
        "Dodota", "Fadis", "Gecha Bore", "Hitosa", "Ilfatu",
        "Jeju", "Kilitu Kara", "Munesa", "Roge", "Seru", "Shanan Gibe",
        "Tiyo", "Tullu Kolchi", "Aje", "Arjo", "Asasa", "Ayer Amba",
        "Boku", "Chancho", "Chefa", "Diga", "Ejersa Goro",
        "Geladin", "Guto Gida", "Harmee", "Holetta Gedames", "Jajura", "Kachise",
        "Lalisa", "Mogor", "Mole", "Muke Turi", "Sagure", "Selka",
        "Shakiso", "Taltal", "Yabello", "Ginir",
        "Gumba", "Hurumu", "Melkabelo", "Qacha", "Shebel Berenta",
        "Wato",
    ],
    "Sidama": [
        "Hawassa", "Yirgalem", "Aleta Wendo", "Bensa", "Bura", "Chuko", "Daye",
        "Hagere Selam", "Hula", "Lokie", "Malga", "Shebedino", "Wondo Genet",
        "Woterso", "Boricha", "Udat Birke",
    ],
    "Somali": [
        "Jijiga", "Gode", "Degehabur", "Kebri Dehar", "Shinile", "Dolo Bay", "Ferfer",
        "Gashamo", "Wardheer", "Awbare", "Babile", "Bare", "Degehabur", "Dolo Odo",
        "Elkere", "Fafan", "Galhamur", "Guradamole", "Harshin", "Kebri Beyah",
        "Korahe", "Shilabo", "Tog Wajale", "Werder", "Debeweyin", "Dagahbur",
        "Denan", "Gode", "Hargele", "Kilil", "Lagahida",
    ],
    "South Ethiopia": [
        "Wolaita Sodo", "Arba Minch", "Jinka", "Bonga", "Gidole", "Konso",
        "Mizan Teferi", "Tepi", "Bench Maji", "Waka", "Key Afer", "Gofa",
        "Basketo", "Dimeka", "Geze Gofa", "Kela", "Omorate", "Turmi", "Yabelo",
        "Abaya", "Amaro", "Chencha", "Dyluta", "Humbo", "Mirab Abaya", "Selam Ber",
    ],
    "SNNPR": [
        "Wolaita Sodo", "Arba Minch", "Dilla", "Hosaena", "Jinka", "Gidole",
        "Butajira", "Chencha", "Wondo Genet", "Soddo", "Tepi", "Karati", "Sawla",
        "Bench Maji", "Areka", "Belo", "Boditi", "Bonke", "Bosa", "Bura", "Cheleleka",
        "Durame", "Gedeo", "Kacha", "Kembata", "Kindo Didaye", "Loma", "Masha",
        "Shone", "Tiya", "Werabe", "Yirgachefe", "Zala", "Alaba Kulito",
    ],
    "South West Ethiopia Peoples' Region": [
        "Bonga", "Mizan Teferi", "Tepi", "Aman", "Bako", "Dima", "Gecha", "Wacha",
        "Gesuba", "Mizan Aman", "Sheko", "Biftu", "Bonga Zuria", "Cheta", "Decha",
        "Gori", "Masha", "Saylem", "Tello", "Uka", "Yeki",
    ],
    "Tigray": [
        "Mekelle", "Adigrat", "Aksum", "Shire", "Alamata", "Adwa", "Abiy Addi",
        "Edaga Hamus", "Hawzen", "Korem", "Maychew", "Wukro", "Zalambessa",
        "Axum", "Freweyni", "Hitsats", "Humera", "Maykadra", "Selekleka", "Sheraro",
        "Werqamba", "Wukro Maray", "Yechila", "Adi Daero", "Adwa", "Dansha",
        "Himora", "Kolla Tembien", "Negash", "Qwiha", "Tsore", "Wukro",
    ],
}


def uniq_sorted(places, capital):
    seen = set()
    out = []
    for p in [capital] + sorted(places, key=lambda s: s.casefold()):
        p = p.strip()
        if not p or p in seen:
            continue
        seen.add(p)
        out.append(p)
    if OTHER not in out:
        out.append(OTHER)
    return out


def main():
    by_region = {}
    for r in REGIONS:
        capital = CAPITALS[r]
        raw = RAW.get(r, [capital])
        by_region[r] = uniq_sorted(raw, capital)

    data = {
        "regionsOrdered": REGIONS,
        "regionCapitals": CAPITALS,
        "citiesByRegion": by_region,
        "version": 1,
    }
    root = pathlib.Path(__file__).resolve().parents[1]
    path = root / "assets" / "data" / "ethiopia_regions_cities.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {path} ({path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
