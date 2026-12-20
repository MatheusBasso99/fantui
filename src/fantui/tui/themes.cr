module Fantui
  module TUI
    # Every theme `/theme` offers: the classic fantui look plus the palette
    # catalog of wavellite (https://sol-vin.github.io/wavellite/, MIT) —
    # its names and colors, mapped onto fantui's roles by `build`.
    module Themes
      extend self

      # id|name|page window text dim link border active accent second third fourth
      CATALOG = <<-TEXT
        warm_paper|Warm Paper|faf6ee faf6ee 1c1c1e 1c1c1e 303030 1c1c1e 1c1c1e 1c1c1e 3a3a3c 545458 303030
        monochrome|Monochrome|ffffff ffffff 000000 555555 000000 000000 000000 000000 333333 555555 777777
        inversion|Inversion|000000 000000 ffffff aaaaaa ffffff ffffff ffffff ffffff dddddd aaaaaa 888888
        monokai|Monokai|272822 1e1f1c f8f8f2 75715e 66d9ef f92672 a6e22e fd971f a6e22e 66d9ef f92672
        candy|Candy|fdf0f8 ffffff 4a2c58 8c6899 d84b9b e5a8d8 d84b9b b8388c d84b9b b8388c e5a8d8
        pastel|Pastel|f7f5ff ffffff 2d2738 786b8e ff6b8b a288e3 ff6b8b 9b5de5 ff6b8b 9b5de5 a288e3
        fos|FOS|0000aa 0000aa ffffff aaaaaa 55ffff ffffff 55ffff ffffff 55ffff ffff55 aaaaaa
        a64_pal|A64 PAL|40318d 40318d 7869c4 787878 94e089 8b3f96 7869c4 bfce72 94e089 67b6bd 8b3f96
        a64_ntsc|A64 NTSC|0000aa 0000aa 0088ff 777777 aaff66 cc44cc 0088ff eeee77 aaff66 aaffee cc44cc
        amigo|Amigo|0055aa 0055aa ffffff aaaaaa ff5500 ffffff ff5500 ff9900 ff9900 ff5500 aaaaaa
        trash80|Trash80|0a0d0a 121612 33ff33 1e881e 66ff66 33ff33 66ff66 33ff33 66ff66 99ff99 00cc00
        classic_green|Nuke|0a0a0a 121212 33ff33 1e881e 66ff66 00cc00 66ff66 33ff33 66ff66 33ff33 1e881e
        aperture|Aperture|1f232a 262a33 ffee55 c4a63a ff9900 ffcc00 ff9100 ffcc00 ff9900 ffee55 ff6600
        smile_os|SmileOS|e6e6ea c0c0c0 000000 444444 b30000 8b0000 c00000 b30000 c00000 8b0000 b30000
        former_rain|The Former Rain|1b1726 261e34 e8ddf5 8a7b9c c77dff a076c5 c77dff d896ff c77dff d896ff a076c5
        ranger|Ranger|1f1914 2c241d d4c39e 8c7355 e06d20 8c603b e57c25 e57c25 e06d20 e57c25 8c603b
        bring_me_hope|Bluebie|002b55 003a70 00c8ff 3a7ca5 66e0ff 00a8e8 00e5ff 00e5ff 66e0ff 00e5ff 00a8e8
        disinherited|Samuel|16120e 281f18 faf4e1 857458 f2a81d d48815 c01111 f2a81d f2a81d d48815 857458
        game_station|GameStation|d2d2d6 e8e8ec 141418 585860 0063be df0024 00a88f c88e00 0063be 00a88f df0024
        game_station_2|GameStation2|090a10 121520 e0e6f0 4a5870 0088ff 00439c 00a2e8 0072ce 0088ff 00a2e8 00439c
        digital_guy|DigitalGuy|000000 110000 ff0000 880000 ff3333 ff0000 ff5555 ff0000 ff3333 ff5555 880000
        playtoy|PlayToy|8bac0f 9bbc0f 0f380f 1b3f1b 0f380f 0f380f 306230 0f380f 1b3f1b 306230 0f380f
        entertainment_system|Entertainment System|e8e8ec d8d8dc 101012 505055 c80018 202024 c80018 c80018 c80018 202024 a0a0a8
        super_es|Super ES|f0f0f5 e2e2ea 1b1924 605c70 5c439b 4f3880 785dba 4f3880 785dba 5c439b 605c70
        m64|M64|232328 32323a d0d0d8 80808a 1e68d8 1e68d8 f0c018 f0c018 24ac4c e62828 f0c018
        playbox|Playbox|2d224b 563f91 ffffff b0a4d0 22c55e 8b75c8 22c55e ef4444 22c55e ef4444 8b75c8
        oui|Oui|e8ecef ffffff 2c3238 788490 00a3e0 0095d0 00c3ff 0095d0 00a3e0 00c3ff 788490
        cross_cube|CrossCube|121412 1a1d1a e2ece2 556855 107c41 107c41 00ff2b 52b736 00ff2b 52b736 107c41
        cross_cube_360|CrossCube 360|e4e8ec ffffff 1e242b 606d7a 107c41 107c41 7fba00 7fba00 107c41 7fba00 606d7a
        creation|Creation|141518 1e2024 e8e8ed 7a7e85 d81b24 c81018 e6222b d4af37 d81b24 e6222b c81018
        game_sprocket|GameSprocket|1c1e22 262930 f4f6fa 767e8c 0088ff e6001a 00c878 0088ff 00c878 0088ff e6001a
        spaces_31|Spaces 3.1|ffffff c0c0c0 000000 404040 000080 000080 008080 000080 008080 004080 000080
        spaces_95|Spaces 95|f0f4f4 c0c0c0 000000 333333 000080 000080 104e8b 000080 104e8b 008080 000080
        spaces_97|Spaces 97|f0f4f8 d4d0c8 000000 333333 000080 2b579a 1084d0 000080 1084d0 2b579a 000080
        spaces_98|Spaces 98|f0f4f4 c0c0c0 000000 444444 000080 000080 10549c 000080 10549c 008080 000080
        spaces_2000|Spaces 2000|f0f4f8 d4d0c8 000000 404040 0a246a 2c5aa0 18429c 0a246a 18429c 5b7b9a 0a246a
        spaces_xp|Spaces XP|e2ebf4 ffffff 0f2545 4e6580 0055ea 0055ea 2e7d32 0055ea 2e7d32 d84315 0055ea
        spaces_xp_royale|Spaces XP Royale|141820 1f2430 f0f4f9 7b8c9e 4090ff 1f5ac8 4090ff 4090ff 10b981 4090ff 1f5ac8
        spaces_vista|Spaces Vista|141c24 1f2b37 f0f4f8 7890a8 00c3ff 0084b4 00c3ff 00c3ff 34d399 00c3ff 0084b4
        spaces_7|Spaces 7|dce8f5 ffffff 1a2b3c 5a7086 0066cc 3385d6 00a0e9 0066cc 00a0e9 3385d6 0066cc
        spaces_8|Spaces 8|eff3f8 ffffff 1e1e1e 555555 0078d7 2b579a 00a300 0078d7 00a300 9f00a7 2b579a
        spaces_10|Spaces 10|1f1f1f 2c2c2c f3f3f3 9e9e9e 26b5ff 0078d4 26b5ff 26b5ff 26b5ff 0078d4 9e9e9e
        spaces_11|Spaces 11|18191c 24272c f8f9fa 8e96a0 4cc2ff 383d44 60cdff 4cc2ff 60cdff 4cc2ff 383d44
        fruit_os|Fruit OS|d6d6d6 ffffff 000000 555555 0000aa 000000 3333cc 0000aa 3333cc 0000aa 555555
        fruit_osx|Fruit OSX|e8ecef ffffff 1d1d1f 6e6e73 007aff 007aff 34c759 007aff 34c759 ff9500 ff3b30
        community|Community|2c001e 380c2a f7f7f7 aea79f ff6331 e95420 ff6331 ff6331 ff6331 e95420 aea79f
        pico_8|Pico-8|1d2b53 1d2b53 fff1e8 83769c 29adff 83769c 29adff ffff27 00e436 ff004d ffa300
        playdate|Playdate|ffc72c ffc72c 111110 3a3a36 111110 111110 111110 111110 20201d 3a3a36 111110
        sweetie_80|Sweetie 80|1a1c2c 333c57 f4f4f4 94b0c2 41a6f6 3b5dc9 73eff7 ffcd75 38b764 ef7d57 a7f070
        oled_micro|OLED Micro|05080c 05080c 00f0ff 0099aa ffffff 00f0ff ffffff f59e0b ffffff f59e0b 0099aa
        dreamcast|Spiral 128|ececec dcdcdc 232328 55555c ff6600 232328 ff6600 ff6600 0055a5 6dc5b8 232328
        saturn|Saturn|dcdde1 cbccd1 22252a 555f6d 192a56 192a56 0f1830 192a56 192a56 0f1830 555f6d
        atomic_purple|Atomic Purple|4b3869 6a528f e8e0f5 bdaece ad9cc1 7e68a0 c83e74 c83e74 ad9cc1 2d572c bdaece
        pocket_advance|Pocket Advance|3f427b 282a52 e0e4f0 9fa5b5 39ff14 9fa5b5 39ff14 39ff14 ff5500 9fa5b5 39ff14
        indiglo_light|Indiglo Light|124742 092623 66fcd4 258575 2de2b6 2de2b6 66fcd4 66fcd4 2de2b6 258575 66fcd4
        gamestation_portable|GameStationPortable|0c0d10 181b22 e0f7fa 758294 29b6f6 c8d1dc 29b6f6 29b6f6 c8d1dc e0f7fa 758294
        gamestation_3|GameStation 3|0e0f14 191b22 d4dae2 8a95a5 ff1744 d4dae2 00e676 ff1744 00e676 d4dae2 8a95a5
        nds_aqua|NDS Aqua|008b9e 005d6b ffffff 80deea 80deea ffffff 80deea 80deea ffffff 80deea 266973
        atarl|AtarL|1a1a1a 5c3a21 f0e6d2 997a54 ff4500 b0b0b0 ff4500 ff4500 b0b0b0 5c3a21 997a54
        mega_shock|Mega Shock|141416 222329 f5f5f5 8f7524 d4af37 d4af37 e53935 e53935 1e88e5 fbc02d 43a047
        engine_16|Engine 16|f2f4f7 e4e7eb 33373d 8e95a0 ff3b30 33373d ff3b30 ff3b30 007aff 8e95a0 33373d
        phosphor_vector|Phosphor Vector|070709 070709 39ff14 1a660a 00e5ff 39ff14 ffffff ffffff 00e5ff ff007f 1a660a
        deck_handheld|Deck Handheld|17191e 0f1013 f1f3f6 667085 1a9fff 1a9fff ff7700 1a9fff ff7700 1a9fff 667085
        orchard_2|Orchard II|e3d8be e3d8be 4a3728 735945 61bb46 4a3728 61bb46 e03a3e fdb827 009ddc 963d97
        snow_white|Snow White|ded7c4 ffffff 000000 888888 34312d 000000 34312d 000000 34312d 888888 000000
        black_cube|Black Cube|121214 1c1c20 ffffff 7d7f85 f9e01e 7d7f85 35b34b f32736 35b34b e52d7e f9e01e
        yellow_tab|YellowTab|dcdfe3 eef0f3 141416 36414e c40000 234b75 ffc400 234b75 ffc400 c40000 36414e
        silicon_indigo|Silicon Indigo|1e3a8a 14285e ffffff c7d2fe 00f0ff 00f0ff e91e63 00f0ff e91e63 005952 5eead4
        bento_pad|Bento Pad|141416 1e1e24 e6e6e6 737373 e00000 e00000 0066cc e00000 0066cc 43a047 737373
        speccy_48k|Speccy 48K|000000 141414 ffffff 666666 00d8d8 00d8d8 d8d800 d80000 00d800 d8d800 00d8d8
        acorn_bbc|Acorn BBC|ded6c4 ded6c4 2b221a 6b5847 e62b1e 2b221a e62b1e e62b1e 00e676 e62b1e 6b5847
        twin_tower|Twin Tower|191b20 0f1013 e8ebf0 5c6370 00ff88 00ff88 ff9900 ff9900 00ff88 ff9900 5c6370
        datacorder_464|Datacorder 464|26282e 1c1d22 f4f4f7 6c727d 27ae60 c0392b 27ae60 c0392b 27ae60 2980b9 f39c12
        rhythm_808|Rhythm 808|18191d 23252b f5f0e1 7a7e88 ff7700 ff7700 f5c400 e02828 f5c400 e02828 ede9de
        acid_303|Acid 303|c2c7cc c2c7cc 26282d 50555e ff0033 26282d ff0033 ff0033 a6ff00 ff0033 50555e
        operator_1|Operator 1|e2e4e2 f0f2f0 1c1d20 4e5158 1658b4 1c1d20 d96500 d96500 198c4f 1658b4 d96500
        boom_bap_16|Boom Bap 16|d4cfc7 d4cfc7 212328 69717d d32f2f 43484f d32f2f d32f2f 7ca4cc 43484f 69717d
        blue_cassette|Blue Cassette|1e4d8c 133563 ffffff c8d1d9 ff6f00 c8d1d9 ff6f00 ff6f00 c8d1d9 ff6f00 8fa0b3
        functionalist|Functionalist|212121 363636 ffffff 7d7d7d ff6d00 ffffff ff6d00 ff6d00 556b2f ff6d00 7d7d7d
        resin_91|Resin 91|18191c 9eaa90 1b241a 595e69 0088ff d4af37 39ff14 d4af37 0088ff 39ff14 595e69
        night_city|Night City|0d0d11 15151c ffffff 5e5073 fcee0a fcee0a 00f0ff fcee0a 00f0ff ff0055 5e5073
        they_fear|They Fear|101014 1c1c24 ffffff 78879e f5a623 3b7dd8 f5a623 f5a623 3b7dd8 b71c1c e65100
        hero_of_time|Hero of Time|0e2417 163824 f5f0db 527a63 ffd700 ffd700 00e5ff ffd700 00e5ff 1565c0 527a63
        kanto_red|Kanto Red|b71c1c c62828 f8f9fa e0d8d8 ffeb3b f8f9fa ffeb3b ffeb3b 1565c0 5e35b1 e0d8d8
        hazard_suit|Hazard Suit|1f2127 14151a e0e0e0 607d8b ff6f00 ff6f00 76ff03 ff6f00 76ff03 d32f2f 607d8b
        vault_101|Vault 101|0c2340 071526 ffcc00 a88700 f5f5f5 ffcc00 ffb000 ffcc00 1eff00 ffb000 a88700
        overworld_85|Overworld 85|5c94fc 3f78e0 ffffff ffffff fcd116 ffffff fcd116 fcd116 e52521 00a800 b84418
        mineshaft|Mineshaft|141316 1e1e24 f0f2f5 9aa0a6 38e6d2 38e6d2 f5a623 38e6d2 ff3333 f5a623 5b8731
        master|Master|3d4528 2a301b eef2e6 707b53 e5a823 e5a823 00e5ff e5a823 00e5ff 7b1fa2 707b53
        faith|Faith|f8f9fa f8f9fa 212529 6c757d e60000 212529 e60000 e60000 00b4d8 ffcc00 6c757d
        ash_of_ember|Ash of Ember|121214 1e1e24 f5f5f5 78909c d84315 d84315 ffb300 d84315 ffb300 546e7a 78909c
        disturbing_the_peace|Disturbing The Peace|0a0a0c 16161c ffffff 6e6e78 e60012 e60012 ffe600 e60012 ffe600 ffffff 6e6e78
        iwasbornintheusa|IWASBORNINTHEUSA|0c0714 180f26 ffffff 5e3a8c 00ffff ff1493 00ffff ff1493 00ffff ffe600 5e3a8c
        solarized_dark|Solarized Dark|002b36 073642 839496 586e75 268bd2 586e75 2aa198 b58900 2aa198 859900 cb4b16
        solarized_light|Solarized Light|fdf6e3 eee8d5 657b83 93a1a1 268bd2 93a1a1 268bd2 cb4b16 2aa198 859900 b58900
        nord_frost|Arctic Frost|2e3440 3b4252 eceff4 a3b1c6 88c0d0 81a1c1 88c0d0 88c0d0 a3be8c ebcb8b bf616a
        catppuccin_mocha|Catppuccin Mocha|1e1e2e 181825 cdd6f4 a6adc8 89b4fa cba6f7 89b4fa cba6f7 a6e3a1 fab387 f9e2af
        vampire_count|Vampire Count|282a36 44475a f8f8f2 6272a4 8be9fd bd93f9 ff79c6 ff79c6 50fa7b ffb86c f1fa8c
        retro_groove|Retro Groove|282828 3c3836 ebdbb2 a89984 83a598 fabd2f 8ec07c fe8019 b8bb26 fabd2f d3869b
        tokyo_midnight|Tokyo Midnight|1a1b26 24283b c0caf5 565f89 7dcfff 7aa2f7 7dcfff bb9af7 73daca ff9e64 e0af68
        dawnbringer_16|DawnBringer 16|140c1c 30346d deeed6 8595a1 6dc2ca 597dce 6dc2ca dad45e 6daa2c d04648 d27d2c
        endesga_32|Endesga 32|0d080d 1f1624 eef4f4 756c7d 73a7c4 7f4e82 73a7c4 edd666 4fb377 f05b5b 756c7d
        TEXT

      # Least contrast against the background for a color to carry meaning.
      LEGIBLE = 2.2

      @@all : Array(Palette)?

      def all : Array(Palette)
        @@all ||= [Theme::DEFAULT] + CATALOG.lines.map { |line| parse(line) }
      end

      # Letters and digits only, so "Solarized Dark" matches "solarized-dark".
      def normalize(text : String) : String
        text.downcase.gsub(/[^a-z0-9]/, "")
      end

      # A theme by id or name, or the only one that contains `query`.
      def find(query : String) : Palette?
        wanted = normalize(query)
        return if wanted.empty?
        exact = all.find { |theme| normalize(theme.id) == wanted || normalize(theme.name) == wanted }
        return exact if exact
        found = all.select { |theme| normalize(theme.id).includes?(wanted) || normalize(theme.name).includes?(wanted) }
        found.first if found.size == 1
      end

      def parse(line : String) : Palette
        id, name, colors = line.strip.split('|')
        build(id, name, colors.split.map { |hex| RGB.hex(hex.to_i(16)) })
      end

      # Maps a catalog palette onto fantui's roles. The screen takes the
      # page color and overlays the window color, as on the catalog's site.
      # Anything too faint to read on the background falls back to the text
      # color.
      def build(id : String, name : String, colors : Array(RGB)) : Palette
        page, window, text, dim, link, border, active, accent, second, third, fourth = colors
        bg = text.contrast(page) >= 3 ? page : window
        text = {RGB.hex(0x000000), RGB.hex(0xFFFFFF)}.max_by(&.contrast(bg)) unless text.contrast(bg) >= 3
        legible = ->(color : RGB) { color.contrast(bg) >= LEGIBLE }
        accent = {accent, active, link}.find(&legible) || text
        ok, warn, hot = temperatures([accent, second, third, fourth, link, active].uniq.select(&legible), bg, text)

        Palette.new(
          id: id, name: name, bg: bg,
          panel: window != bg && text.contrast(window) >= 4.5 ? window : bg.mix(text, 0.08),
          text: text,
          dim: dim != text && dim.contrast(bg) >= 2 ? dim : bg.mix(text, 0.62),
          border: border.contrast(bg) >= 1.25 ? border : bg.mix(text, 0.35),
          grid: bg.mix(text, 0.16), accent: accent, ok: ok, warn: warn, hot: hot,
          special: {link, second, third}.find { |color| legible.call(color) && color != accent } || accent,
          area: bg.mix(accent, 0.14), selected: bg.mix(accent, 0.26))
      end

      # Cool, warm and hot out of a palette that has no such roles: its
      # green, orange/yellow and red when it has them; otherwise its coolest
      # color, a neutral and its warmest (or brightest) one, so the three
      # always read as a ramp.
      private def temperatures(pool : Array(RGB), bg : RGB, text : RGB) : {RGB, RGB, RGB}
        vivid = pool.select { |color| color.saturation >= 0.2 }
        hot = nearest(vivid, 0.0, 35.0)
        warn = nearest(vivid.reject { |color| color == hot }, 40.0, 25.0)
        hot, warn = warn, nil unless hot
        ok = nearest(vivid, 130.0, 55.0)
        # No green: the coolest color left (cyan, blue, violet), or a neutral.
        ok ||= vivid.reject { |color| color == hot || color == warn || gap(color, 15.0) < 90 }.max_by? { |color| gap(color, 15.0) }
        ok ||= bg.mix(text, 0.7)
        hot ||= text
        ok = bg.mix(hot, 0.55) if ok == hot
        warn ||= hot == text ? ok.mix(text, 0.5) : text
        {ok, warn, hot}
      end

      private def gap(color : RGB, hue : Float64) : Float64
        distance = (color.hue - hue).abs
        Math.min(distance, 360 - distance)
      end

      # The color of `colors` whose hue is closest to `hue`, if within `within` degrees.
      private def nearest(colors : Array(RGB), hue : Float64, within : Float64) : RGB?
        colors.select { |color| gap(color, hue) <= within }.min_by? { |color| gap(color, hue) }
      end
    end
  end
end
