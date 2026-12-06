# frozen_string_literal: true

require_relative 'triz_matrisi'

module YenilikAlgoritmasi
  # Kullanıcının seçimleri ile System 1 karar modelinin kalibreli olasılıklarını
  # karşılaştırıp ceza puanı, XP, seviye, rozet ve canlı hız kıyaslaması üreten motor.
  class KarneHesaplayici
    SYSTEM2_ALT_SINIR_MS = 5_000.0
    SYSTEM2_UST_SINIR_MS = 11_000.0
    SYSTEM2_ORTALAMA_ADIM_MS = 8_000.0

    SONUC_DURUMLARI = %i[
      tam_isabet
      yakin_aday
      makul_alternatif
      zayif_aday
      uzak_aday
      fail_closed_korundu
      fail_closed_ihlali
    ].freeze

    # Tek bir karar adımının karşılaştırma kaydı.
    class AdimSonucu
      attr_reader :adim_etiketi, :adaylar, :kullanici_id, :model_yaniti,
                  :durum, :ceza_puani, :kazanilan_xp, :yorum

      SONUC_DURUMLARI.each do |durum_adi|
        define_method(:"#{durum_adi}?") do
          @durum == durum_adi
        end
      end

      def initialize(adim_etiketi:, adaylar:, kullanici_id:, model_yaniti:, durum:, ceza_puani:, kazanilan_xp:, yorum:)
        @adim_etiketi = adim_etiketi.to_s
        @adaylar = adaylar
        @kullanici_id = kullanici_id.to_s
        @model_yaniti = model_yaniti
        @durum = durum.to_sym
        @ceza_puani = ceza_puani.to_i
        @kazanilan_xp = kazanilan_xp.to_i
        @yorum = yorum.to_s
        freeze
      end

      def model_birinci_id
        @model_yaniti.secim
      end

      def model_birinci_olasilik
        @model_yaniti.aday_olasiligi(model_birinci_id)
      end

      def model_ikinci_id
        ikinci = @model_yaniti.ikinci_guclu_aday
        ikinci&.first
      end

      def model_ikinci_olasilik
        ikinci = @model_yaniti.ikinci_guclu_aday
        ikinci ? ikinci[1] : 0.0
      end

      def kullanici_olasiligi
        @model_yaniti.aday_olasiligi(@kullanici_id)
      end

      def gecikme_ms
        @model_yaniti.gecikme_ms
      end

      def kullanici_basligi
        kisa_baslik(@kullanici_id)
      end

      def model_birinci_basligi
        kisa_baslik(model_birinci_id)
      end

      def model_ikinci_basligi
        model_ikinci_id ? kisa_baslik(model_ikinci_id) : '-'
      end

      def ozet_satiri
        birinci_yuzde = yuzde_metni(model_birinci_olasilik)
        ikinci_parca = if model_ikinci_id
                         " (2. güçlü: %#{yuzde_metni(model_ikinci_olasilik)} #{model_ikinci_basligi})"
                       else
                         ''
                       end

        ceza_ifadesi = if @ceza_puani.zero?
                         '0 ceza puanı (Tam Uyum!)'
                       else
                         "#{@ceza_puani} ceza puanı"
                       end

        "#{@adim_etiketi}: Model %#{birinci_yuzde} #{model_birinci_basligi} dedi#{ikinci_parca}. " \
          "Sen #{kullanici_basligi} dedin → #{ceza_ifadesi}."
      end

      private

      def kisa_baslik(aday_id)
        bulunan = TrizMatrisi.aday_bul(@adaylar, aday_id)
        tam = bulunan ? bulunan.fetch(:baslik) : aday_id.to_s
        tam.split(' (').first.to_s.strip
      end

      def yuzde_metni(oran)
        deger = (oran.to_f * 100.0).round(1)
        (deger % 1).zero? ? deger.to_i.to_s : format('%.1f', deger)
      end
    end

    # Bir turun tüm adım sonuçlarını, hız kıyasını ve oyunlaştırma ödüllerini tutan karne.
    class TurKarnesi
      attr_reader :tur_no, :niyet, :adimlar, :saglayici_etiketi,
                  :fail_closed_tetiklendi, :fail_closed_aciklamasi,
                  :toplam_ceza, :toplam_xp, :uyum_orani, :seviye, :rozetler, :hiz_kiyasi

      def initialize(
        tur_no:,
        niyet:,
        adimlar:,
        saglayici_etiketi:,
        seviye:,
        rozetler:,
        hiz_kiyasi:,
        fail_closed_tetiklendi: false,
        fail_closed_aciklamasi: nil
      )
        @tur_no = tur_no.to_i
        @niyet = niyet.to_s
        @adimlar = adimlar.freeze
        @saglayici_etiketi = saglayici_etiketi.to_s
        @fail_closed_tetiklendi = !fail_closed_tetiklendi.nil? && fail_closed_tetiklendi != false
        @fail_closed_aciklamasi = fail_closed_aciklamasi&.to_s
        @toplam_ceza = adimlar.sum(&:ceza_puani)
        @toplam_xp = adimlar.sum(&:kazanilan_xp)
        @uyum_orani = uyum_hesapla(adimlar)
        @seviye = seviye.to_s
        @rozetler = rozetler.freeze
        @hiz_kiyasi = hiz_kiyasi.freeze
        freeze
      end

      def fail_closed?
        @fail_closed_tetiklendi
      end

      def toplam_model_ms
        @hiz_kiyasi.fetch(:toplam_system1_ms)
      end

      def ortalama_model_ms
        @hiz_kiyasi.fetch(:ortalama_system1_ms)
      end

      private

      def uyum_hesapla(adimlar)
        return 0.0 if adimlar.empty?

        maksimum_xp = adimlar.size * 35.0
        ((@toplam_xp / maksimum_xp) * 100.0).clamp(0.0, 100.0).round(1)
      end
    end

    class << self
      def adim_degerlendir(adim_etiketi:, adaylar:, kullanici_id:, model_yaniti:)
        secilen_id = kullanici_id.to_s
        raise ArgumentError, "Geçersiz kullanıcı seçimi: #{secilen_id}" unless TrizMatrisi.gecerli_id?(adaylar, secilen_id)

        durum, ceza, xp, yorum = puan_kurali_uygula(secilen_id, model_yaniti)

        AdimSonucu.new(
          adim_etiketi: adim_etiketi,
          adaylar: adaylar,
          kullanici_id: secilen_id,
          model_yaniti: model_yaniti,
          durum: durum,
          ceza_puani: ceza,
          kazanilan_xp: xp,
          yorum: yorum
        )
      end

      def karne_olustur(
        niyet:,
        adimlar:,
        saglayici_etiketi:,
        tur_no: 1,
        fail_closed_tetiklendi: false,
        fail_closed_aciklamasi: nil
      )
        raise ArgumentError, 'Karne için en az 1 adım sonucu gereklidir.' if adimlar.nil? || adimlar.empty?

        toplam_ceza = adimlar.sum(&:ceza_puani)
        hiz_kiyasi = hiz_kiyasi_hesapla(adimlar)
        seviye = seviye_belirle(toplam_ceza, adimlar.size, fail_closed_tetiklendi)
        rozetler = rozetleri_belirle(adimlar, hiz_kiyasi, tur_no)

        TurKarnesi.new(
          tur_no: tur_no,
          niyet: niyet,
          adimlar: adimlar,
          saglayici_etiketi: saglayici_etiketi,
          seviye: seviye,
          rozetler: rozetler,
          hiz_kiyasi: hiz_kiyasi,
          fail_closed_tetiklendi: fail_closed_tetiklendi,
          fail_closed_aciklamasi: fail_closed_aciklamasi
        )
      end

      def oturum_ozeti_hesapla(karneler)
        return nil if karneler.nil? || karneler.empty?

        toplam_adim = karneler.sum { |k| k.adimlar.size }
        toplam_ms = karneler.sum(&:toplam_model_ms).round(2)

        {
          tur_sayisi: karneler.size,
          toplam_adim: toplam_adim,
          toplam_ceza: karneler.sum(&:toplam_ceza),
          toplam_xp: karneler.sum(&:toplam_xp),
          ortalama_uyum: (karneler.sum(&:uyum_orani) / karneler.size.to_f).round(1),
          ortalama_gecikme_ms: toplam_adim.positive? ? (toplam_ms / toplam_adim).round(2) : 0.0,
          tum_rozetler: karneler.flat_map(&:rozetler).uniq
        }
      end

      private

      def puan_kurali_uygula(kullanici_id, model_yaniti)
        kullanici_other = (kullanici_id == TrizMatrisi::OTHER_ID)
        model_fail_closed = model_yaniti.fail_closed?
        p_max = model_yaniti.aday_olasiligi(model_yaniti.secim)
        p_user = model_yaniti.aday_olasiligi(kullanici_id)
        fark = (p_max - p_user).round(6)
        ikinci_id = model_yaniti.ikinci_guclu_aday&.first

        if model_fail_closed && kullanici_other
          return [
            :fail_closed_korundu,
            0,
            35,
            'Kapsam dışı / karşılıksız durumu doğru yakaladın (Fail-Closed Korundu).'
          ]
        end

        if model_fail_closed && !kullanici_other
          return [
            :fail_closed_ihlali,
            5,
            0,
            'Model uygun seçenek olmadığını (other/none) belirledi; zorlama eşleştirme yapıldı!'
          ]
        end

        if !model_fail_closed && kullanici_other && p_user < 0.25
          return [
            :fail_closed_ihlali,
            5,
            0,
            'Seçeneklerde güçlü bir mühendislik karşılığı varken gereksiz yere other/none seçildi.'
          ]
        end

        if kullanici_id == model_yaniti.secim
          return [
            :tam_isabet,
            0,
            35,
            'Tam İsabet! System 1 karar modeliyle aynı birincil adayı seçtin.'
          ]
        end

        if fark <= 0.25 || (kullanici_id == ikinci_id && p_user >= 0.28)
          return [
            :yakin_aday,
            1,
            24,
            'Çok yakın tercih; modelin yüksek olasılık verdiği güçlü ikincil aday.'
          ]
        end

        if kullanici_id == ikinci_id || p_user >= 0.10
          return [
            :makul_alternatif,
            2,
            15,
            'Makul mühendislik alternatifi; ancak birincil TRIZ çözümü kadar baskın değil.'
          ]
        end

        if p_user >= 0.03
          return [
            :zayif_aday,
            3,
            5,
            'Düşük olasılıklı tercih; çelişkiyi yan etkiler bırakarak çözme riski taşıyor.'
          ]
        end

        [
          :uzak_aday,
          4,
          0,
          'Model bu seçeneğe neredeyse sıfır olasılık verdi; çelişki matrisiyle uyumsuz.'
        ]
      end

      def hiz_kiyasi_hesapla(adimlar)
        adim_sayisi = adimlar.size
        toplam_ms = adimlar.sum(&:gecikme_ms).round(2)
        ortalama_ms = (toplam_ms / adim_sayisi.to_f).round(2)
        girdi_token = adimlar.sum { |a| a.model_yaniti.girdi_token }
        cikti_token = adimlar.sum { |a| a.model_yaniti.cikti_token }

        system2_alt_toplam_ms = (adim_sayisi * SYSTEM2_ALT_SINIR_MS).round(0)
        system2_ust_toplam_ms = (adim_sayisi * SYSTEM2_UST_SINIR_MS).round(0)
        system2_ort_toplam_ms = adim_sayisi * SYSTEM2_ORTALAMA_ADIM_MS
        etkin_payda = [toplam_ms, 1.0].max
        hizlanma_katsayisi = (system2_ort_toplam_ms / etkin_payda).round(1)

        {
          adim_sayisi: adim_sayisi,
          toplam_system1_ms: toplam_ms,
          ortalama_system1_ms: ortalama_ms,
          system2_adim_araligi_ms: '5.000 - 11.000 ms',
          system2_toplam_araligi_ms: "#{tam_sayi_formatla(system2_alt_toplam_ms)} - #{tam_sayi_formatla(system2_ust_toplam_ms)} ms",
          hizlanma_katsayisi: hizlanma_katsayisi,
          toplam_girdi_token: girdi_token,
          toplam_cikti_token: cikti_token,
          yorum: "System 1 karar modeli #{adim_sayisi} kararı toplam #{toplam_ms} ms'de " \
                 "(ort. #{ortalama_ms} ms/karar, #{cikti_token} çıktı tokenı) üretti; " \
                 "serbest metin üreten System 2 LLM'e (~8.000 ms/karar) kıyasla ~#{hizlanma_katsayisi}x daha hızlı!"
        }
      end

      def seviye_belirle(toplam_ceza, adim_sayisi, fail_closed_tetiklendi)
        if fail_closed_tetiklendi
          return toplam_ceza.zero? ? 'Fail-Closed Sınır Muhafızı (S-Seviye)' : 'Fail-Closed Uyarısı (Gözden Geçir)'
        end

        ortalama_ceza = toplam_ceza.to_f / adim_sayisi
        if toplam_ceza.zero?
          'Altshuller Başmimarı (Seviye 5 - Kusursuz Senkron)'
        elsif ortalama_ceza <= 0.75
          'Kıdemli TRIZ Mühendisi (Seviye 4)'
        elsif ortalama_ceza <= 1.75
          'Sistem Tasarımcısı (Seviye 3)'
        elsif ortalama_ceza <= 2.75
          'Gelişen Mühendis (Seviye 2)'
        else
          'Matris Çırağı (Seviye 1)'
        end
      end

      def rozetleri_belirle(adimlar, hiz_kiyasi, tur_no)
        rozetler = []
        rozetler << 'Kusursuz System 1 Senkronu' if adimlar.all? { |a| a.ceza_puani.zero? }
        rozetler << 'Fail-Closed Muhafızı' if adimlar.any?(&:fail_closed_korundu?)
        rozetler << 'Işık Hızı Refleksi (<350 ms)' if hiz_kiyasi.fetch(:ortalama_system1_ms) < 350.0
        rozetler << 'TRIZ Çelişki Avcısı' if adimlar.size >= 3 && adimlar.last.ceza_puani <= 1
        rozetler << "Çoklu Senaryo Ustası (Tur #{tur_no})" if tur_no >= 2
        rozetler << 'Azimli Mühendis' if rozetler.empty?
        rozetler
      end

      def tam_sayi_formatla(sayi)
        sayi.to_i.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1.').reverse
      end
    end
  end
end
