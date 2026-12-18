"""Makes the art playmats (2400 x 1400, 12:7) and their thumbnails from official Magic: The Gathering
wallpapers that Wizards of the Coast published at magic.wizards.com/en/news#wallpapers (2560 x 1600).
Each is cut to 12:7 from its top, which drops the bar with the set's logo along the bottom.
Names and artists are in Global/mtg/mats.lua, in the same order. Needs pillow.
Run from the project folder: python3 assets/make_art_mats.py"""
import io
import os
import urllib.request

from PIL import Image

CTF = "https://images.ctfassets.net/s5n2t79q9icq/"
WOTC = "https://media.wizards.com/2026/images/daily/ANBOskdovj/"
SOURCES = {
    "demonic-ruckus": CTF + "7wZoyk7j67GygHwK9ftOtG/ae9c8b6375a229b7479630e28298e86a/Wallpaper_2560x1600_Demonic_Ruckus.jpg",
    "grand-arbiter": CTF + "7DzQpt9oeXikagyuIkE5Yd/6bdda75eb0e9e2f340e51fb0bf0fe28d/grand-arbiter-augustin-iv-2x2-background-2560x1600.jpg",
    "baldurs-gate": CTF + "7DaBBdznWtcYfH2gSgvLuw/3e2814fa972a1413e20e3099f43100b8/baldurs-gate-clb-background-2560x1600.jpg",
    "beanstalk-wurm": CTF + "4KS0oS8OJj4kVZdReRWgkW/314786fd1936f0bee311e4057694d53e/Wallpaper_2560x1600_Beanstalk_Wurm.png",
    "gishath": CTF + "2WxH0HUN7lRveGnd6Brzvq/5f2eb3bc62f102f04c07140d63f682ed/Wallpaper_2560x1600_Gishath__Sun-s_Avatar.png",
    "ashiok": CTF + "5EyJnph3Fi52sAsnveOcje/395ff9d109fb6496379ea2c69a7bf94a/Wallpaper_2560x1600_Ashiok__Wicked_Manipulator.png",
    "zacama": CTF + "3PESDM7lVnE3SR65GMXvti/034ab8e0cbb01012c6e36cb1b4363231/Wallpaper_2560x1600_Zacama__Primal_Calamity.png",
    "calamity-of-the-titans": CTF + "2mbmT5rUUTynpisnYCrTUx/f2ab290ae36b62211cffc785f7df0567/Wallpaper_2560x1600_Calamity_of_the_Titans.png",
    "wrenn-and-six": CTF + "odKiKVGGr3iOvgfayIhRk/50025904ada98d35a905e645eeb1bac0/wrenn-and-six-2x2-background-2560x1600.jpg",
    "senseis-top": CTF + "4lPOwvxDxmoi0eis1NsNPm/27b7dd2cdb626d7ee1bb9f36a4f33c2c/senseis-divining-top-2x2-background-2560x1600.jpg",
    "mana-vault": CTF + "3A6Gro0WExxRutd4T3qT9D/21b67308c465fe389d2e8ab086fb771f/mana-vault-2x2-background-2560x1600.jpg",
    "kozilek": CTF + "402UlhSsGm2uHWmE4PJ1E4/0a4b856d016a0416fe5494a6bd6ac554/kozilek-butcher-of-truth-2x2-background-2560x1600.jpg",
    "emrakul": WOTC + "ku2YxnaZFO_2560x1600.jpg",
    "lightning-helix": CTF + "1hQfoXX6gaPJtbkBaqRbNQ/ee032f3e383782b23a1148c2f9a563d8/MKM-028_KWLSNFAG3_2560x1600.jpg",
    "vraska": CTF + "5BTKnnMc8g8QdjeLw01ZAu/8a011439542761c7deb9a32f7cfd6002/Wallpaper_2560x1600_Vraska__the_Silencer.jpg",
    "rakdos": CTF + "7yBHOsKx5Ovt7b15YENI40/d21590b557700b67d1ea41185cca9bcb/Wallpaper_MKM_Rakdos_Patron_of_Chaos_2560x1600.jpg",
    "edgewall-inn": CTF + "3XYKfSoukZpXJbcHkmHjHI/a790e046e344e1a296a2e29b23377a7d/Wallpaper_2560x1600_Edgewall_Inn.png",
    "talion": CTF + "1L5h4TbAn5f42hlYrHb8rb/c2680089e53a3f802ab95740bcb6d8f4/Wallpaper_2560x1600_Talion__the_Kindly_Lord.png",
    "tasha": CTF + "18e0U9IVsUa0POQMa0LpEK/471211107f973c472b90b813dddba8e8/tasha-the-witch-queen-clb-background-2560x1600.jpg",
    "huatli": CTF + "5eTNHy1AM0aCrtzcPUyMsV/6703d46d4f5f6fe317aad07b1ce43c49/Wallpaper_2560x1600_Huatli__Poet_of_Unity.png",
    "narci": CTF + "12KjD4mykR2b0owLV4qCLt/5d9a53340ff3e4dd40504c914f6324b3/Wallpaper_2560x1600_Narci__Fable_Singer.png",
    "nissa": WOTC + "nCVwNN6U9s_2560x1600.jpg",
    "step-between-worlds": CTF + "6dYQpBzP0Pv1lVQJBbxPYH/fcba25225cde7e8716bc8ecf8a687def/Wallpaper_2560x1600_Step_Between_Worlds.jpg",
    "hulking-raptor": CTF + "784QBYHlOHwAOmT7z2ME5h/3e6ba3034334fd6c181c21cb75b5d1ca/Wallpaper_2560x1600_Hulking_Raptor.png",
    "szarekh": CTF + "4oQE88KQyWCtjB9I8zOtfV/9424ec681a131ee2cbcb1c156f095e9a/422700_szarekh_the_silent_king_2560x1600_wallpaper.jpg",
}
OUT = os.path.join("assets", "playmats", "art")
W, H, THUMB = 2400, 1400, (360, 210)
BAR = 215  # of 1600 rows: the logo bar along the bottom


def main():
    os.makedirs(os.path.join(OUT, "thumbs"), exist_ok=True)
    for key, url in SOURCES.items():
        request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        img = Image.open(io.BytesIO(urllib.request.urlopen(request).read())).convert("RGB")
        w, h = img.size
        keep = h - BAR * h // 1600
        wide = keep * 12 // 7
        left = (w - wide) // 2
        mat = img.crop((left, 0, left + wide, keep)).resize((W, H), Image.LANCZOS)
        mat.save(os.path.join(OUT, key + ".jpg"), quality=85, optimize=True, progressive=True)
        mat.resize(THUMB, Image.LANCZOS).save(os.path.join(OUT, "thumbs", key + ".jpg"), quality=82, optimize=True)
        print(key)


if __name__ == "__main__":
    main()
