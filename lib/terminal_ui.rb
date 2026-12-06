# frozen_string_literal: true

module YenilikAlgoritmasi
  # Terminal çıktısını renkli tablolar, çerçeveler ve okunaklı oyunlaştırma
  # bileşenleriyle sunan yardımcı sınıf.
  class TerminalUI
    RENKLER = {
      sifirla: "\e[0m",
      kalin: "\e[1m",
      soluk: "\e[2m",
      yesil: "\e[32m",
      sari: "\e[33m",
      mavi: "\e[34m",
      mor: "\e[35m",
      camgobegi: "\e[36m",
      kirmizi: "\e[31m"
    }.freeze

    GENISLIK = 92

    def initialize(output: $stdout, renkli: true)
      @output = output
      @renkli = renkli
    end

    def acilis_basligi_yazdir(saglayici_etiketi)
      cizgi = '═' * GENISLIK
      yazdir renklendir("╔#{cizgi}╗", :camgobegi, :kalin)
      yazdir renklendir("║#{ortala('YAZILIM MÜHENDİSLİĞİ İÇİN TRIZ YENİLİK ALGORİTMASI (System 1 + TRIZ)', GENISLIK)}║", :camgobegi, :kalin)
      yazdir renklendir("║#{ortala("Aktif Karar Motoru: #{saglayici_etiketi}", GENISLIK)}║", :mavi)
      yazdir renklendir("╚#{cizgi}╝", :camgobegi, :kalin)
      yazdir ''
    end

    def adim_basligi_yazdir(adim_no, baslik, aciklama = nil)
      yazdir ''
      yazdir renklendir("┌─ [ADIM #{adim_no}] #{baslik} " + ('─' * [GENISLIK - baslik.length - 14, 4].max), :mor, :kalin)
      yazdir renklendir("│ #{aciklama}", :soluk) if aciklama
    end

    def ornek_niyetleri_yazdir(ornekler)
      yazdir renklendir('│ İpucu — Kendi probleminizi doğrudan yazabilir veya örnek senaryo için H1..H5 girebilirsiniz:', :soluk)
      ornekler.each_with_index do |metin, idx|
        yazdir renklendir("│   [H#{idx + 1}] #{metin}", :soluk)
      end
    end

    def adaylari_listele(adaylar)
      adaylar.each_with_index do |aday, indeks|
        numara = indeks + 1
        other_mi = aday[:id] == TrizMatrisi::OTHER_ID
        etiket_renk = other_mi ? :sari : :camgobegi
        baslik = renklendir("#{numara}) #{aday.fetch(:baslik)}", etiket_renk, :kalin)
        kod = renklendir("[#{aday.fetch(:triz_kodu)}]", :soluk)
        yazdir "│   #{baslik} #{kod}"
        yazdir "│      #{aday.fetch(:aciklama)}"
      end
      yazdir renklendir('│ (Arka planda System 1 karar modeli paralel olarak olasılık dağılımını hesaplıyor...)', :soluk)
    end

    def istem_yazdir(mesaj)
      @output.print renklendir("└─▸ #{mesaj}", :kalin)
      @output.flush if @output.respond_to?(:flush)
    end

    def bilgi_yazdir(mesaj)
      yazdir renklendir("  ℹ #{mesaj}", :mavi)
    end

    def hata_yazdir(mesaj)
      yazdir renklendir("  ✖ #{mesaj}", :kirmizi, :kalin)
    end

    def fail_closed_uyarisi_yazdir(aciklama)
      yazdir ''
      yazdir renklendir('╔' + ('═' * GENISLIK) + '╗', :sari, :kalin)
      yazdir renklendir("║#{ortala('⚠ FAIL-CLOSED GÜVENLİK KAPISI DEVREYE GİRDİ (other/none)', GENISLIK)}║", :sari, :kalin)
      yazdir renklendir('╚' + ('═' * GENISLIK) + '╝', :sari, :kalin)
      yazdir renklendir("  #{aciklama}", :sari)
    end

    def karne_yazdir(karne)
      yazdir ''
      cizgi = '═' * GENISLIK
      yazdir renklendir("╔#{cizgi}╗", :yesil, :kalin)
      yazdir renklendir("║#{ortala("ADIM 4 — OYUNLAŞTIRILMIŞ TRIZ & SYSTEM 1 KARNESİ (TUR ##{karne.tur_no})", GENISLIK)}║", :yesil, :kalin)
      yazdir renklendir("╚#{cizgi}╝", :yesil, :kalin)
      yazdir "  #{renklendir('Niyet / Problem:', :kalin)} #{karne.niyet}"
      yazdir "  #{renklendir('Karar Modeli   :', :kalin)} #{karne.saglayici_etiketi}"
      yazdir ''

      tablo_yazdir(karne.adimlar)
      yazdir ''
      yazdir renklendir('  ── Adım Adım Olasılık Karşılaştırması ──', :mor, :kalin)
      karne.adimlar.each do |adim|
        renk = ceza_rengi(adim.ceza_puani)
        yazdir "  • #{renklendir(adim.ozet_satiri, renk)}"
        yazdir renklendir("    ↳ Not: #{adim.yorum}", :soluk)
      end

      hiz_kutusu_yazdir(karne.hiz_kiyasi)
      skor_ozeti_yazdir(karne)
    end

    def oturum_ozeti_yazdir(ozet)
      return if ozet.nil?

      yazdir ''
      yazdir renklendir('┌─ ÇOKLU TUR OTURUM ÖZETİ ' + ('─' * (GENISLIK - 26)), :camgobegi, :kalin)
      yazdir "│ Tamamlanan Tur Sayısı : #{ozet.fetch(:tur_sayisi)} tur (#{ozet.fetch(:toplam_adim)} paralel karar)"
      yazdir "│ Toplam Ceza Puanı     : #{ozet.fetch(:toplam_ceza)} ceza puanı"
      yazdir "│ Toplam Kazanılan XP   : #{ozet.fetch(:toplam_xp)} XP (Ortalama Uyum: %#{ozet.fetch(:ortalama_uyum)})"
      yazdir "│ Ortalama System 1 Hızı: #{ozet.fetch(:ortalama_gecikme_ms)} ms / karar"
      yazdir "│ Kazanılan Rozetler    : #{ozet.fetch(:tum_rozetler).join(' | ')}"
      yazdir renklendir('└' + ('─' * (GENISLIK - 1)), :camgobegi, :kalin)
    end

    private

    def tablo_yazdir(adimlar)
      baslik_satiri = format(
        '  %-19s │ %-24s │ %-22s │ %-6s │ %-9s',
        'Adım', 'Model #1 (%Güven)', 'Senin Seçimin (%Model)', 'Ceza', 'Yanıt(ms)'
      )
      ayirici = '  ' + ('─' * 19) + '┼' + ('─' * 26) + '┼' + ('─' * 24) + '┼' + ('─' * 8) + '┼' + ('─' * 10)

      yazdir renklendir(baslik_satiri, :kalin)
      yazdir renklendir(ayirici, :soluk)

      adimlar.each do |adim|
        model_metni = kes("%#{yuzde(adim.model_birinci_olasilik)} #{adim.model_birinci_basligi}", 24)
        kullanici_metni = kes("#{adim.kullanici_basligi} (%#{yuzde(adim.kullanici_olasiligi)})", 22)
        satir = format(
          '  %-19s │ %-24s │ %-22s │ %-6s │ %7.1f ms',
          kes(adim.adim_etiketi, 19),
          model_metni,
          kullanici_metni,
          "#{adim.ceza_puani} puan",
          adim.gecikme_ms
        )
        yazdir renklendir(satir, ceza_rengi(adim.ceza_puani))
      end
    end

    def hiz_kutusu_yazdir(hiz)
      yazdir ''
      yazdir renklendir('  ── ⚡ Hız Ölçümü: System 1 (Karar Modeli) vs. System 2 (Generative LLM) ──', :camgobegi, :kalin)
      yazdir "  • System 1 Canlı Toplam Süre   : #{renklendir("#{hiz.fetch(:toplam_system1_ms)} ms", :yesil, :kalin)} " \
             "(Ortalama: #{hiz.fetch(:ortalama_system1_ms)} ms/adım | Çıktı Tokenı: #{hiz.fetch(:toplam_cikti_token)})"
      yazdir "  • System 2 LLM Referans Süresi : #{hiz.fetch(:system2_toplam_araligi_ms)} " \
             "(Adım başı #{hiz.fetch(:system2_adim_araligi_ms)}, serbest metin üretimi)"
      yazdir "  • Canlı Hızlanma Katsayısı     : #{renklendir("~#{hiz.fetch(:hizlanma_katsayisi)}x DAHA HIZLI", :camgobegi, :kalin)}"
      yazdir renklendir("    ↳ Ölçüm Notu: #{hiz.fetch(:yorum)}", :soluk)
    end

    def skor_ozeti_yazdir(karne)
      yazdir ''
      yazdir renklendir('  ── 🏆 Oyunlaştırma Skoru ve Rozetler ──', :yesil, :kalin)
      ceza_renk = ceza_rengi(karne.toplam_ceza)
      yazdir "  • Toplam Ceza Puanı : #{renklendir("#{karne.toplam_ceza} ceza puanı", ceza_renk, :kalin)}"
      yazdir "  • Toplam Deneyim    : #{renklendir("#{karne.toplam_xp} XP", :camgobegi, :kalin)} (Model Uyum Oranı: %#{karne.uyum_orani})"
      yazdir "  • Mühendislik Ünvanı: #{renklendir(karne.seviye, :mor, :kalin)}"
      yazdir "  • Rozetler          : #{karne.rozetler.map { |r| "[#{r}]" }.join(' ')}"
      yazdir ''
    end

    def ceza_rengi(ceza)
      return :yesil if ceza.zero?
      return :sari if ceza <= 2

      :kirmizi
    end

    def yuzde(oran)
      ((oran.to_f * 100.0).round(0)).to_i
    end

    def kes(metin, uzunluk)
      str = metin.to_s
      return str if str.length <= uzunluk

      "#{str[0, uzunluk - 1]}…"
    end

    def ortala(metin, genislik)
      str = metin.to_s
      bosluk = [genislik - str.length, 0].max
      sol = bosluk / 2
      sag = bosluk - sol
      (' ' * sol) + str + (' ' * sag)
    end

    def renklendir(metin, *stiller)
      return metin.to_s unless @renkli

      kodlar = stiller.map { |s| RENKLER.fetch(s, '') }.join
      "#{kodlar}#{metin}#{RENKLER[:sifirla]}"
    end

    def yazdir(satir = '')
      @output.puts(satir)
    end
  end
end
