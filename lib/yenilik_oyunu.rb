# frozen_string_literal: true

require_relative 'triz_matrisi'
require_relative 'decision_client'
require_relative 'karne_hesaplayici'
require_relative 'terminal_ui'

module YenilikAlgoritmasi
  # 4 adımlı interaktif TRIZ + System 1 Karar Modeli akışını ve çoklu tur döngüsünü yöneten orkestratör.
  class YenilikOyunu
    CIKIS_KOMUTLARI = %w[q quit exit cikis çıkış].freeze

    attr_reader :karneler

    def initialize(decision_client:, input: $stdin, output: $stdout, renkli: true, coklu_tur: true)
      @decision_client = decision_client
      @input = input
      @output = output
      @ui = TerminalUI.new(output: output, renkli: renkli)
      @coklu_tur = coklu_tur
      @karneler = []
    end

    def baslat
      @ui.acilis_basligi_yazdir(@decision_client.saglayici_etiketi)

      tur_no = 1
      loop do
        karne = tek_tur_oyna(tur_no)
        break if karne.nil?

        @karneler << karne
        break unless @coklu_tur && devam_edilsin_mi?

        tur_no += 1
      end

      @ui.oturum_ozeti_yazdir(KarneHesaplayici.oturum_ozeti_hesapla(@karneler)) if @karneler.size >= 2
      @karneler
    end

    def tek_tur_oyna(tur_no = 1)
      niyet = niyet_iste(tur_no)
      return nil if niyet.nil?

      adimlar = []

      # ADIM 2: İyileştirilecek Problemi Seçme (Kullanıcı + Paralel System 1 Karar Modeli)
      problem_adaylari = TrizMatrisi.problem_adaylari
      problem_sonucu = paralel_adim_yurut(
        adim_no: '2',
        adim_etiketi: 'Adım 2 (Problem)',
        baslik: 'İyileştirilecek Yazılım Mühendisliği Problemini Seçin',
        aciklama: 'Hangi mühendislik parametresini iyileştirmek istiyorsunuz?',
        soru_id: 'iyilestirilecek_problem',
        baglam: "Kullanıcı Niyeti / Problemi: #{niyet}",
        yonerge: 'Kullanıcının yaşadığı yazılım mühendisliği niyetini analiz et ve iyileştirilmek istenen ' \
                 'birincil mühendislik problemini seç. Eğer niyet yazılım mühendisliğiyle tamamen alakasızsa ' \
                 "veya seçeneklerin hiçbirine uymuyorsa 'other' seç.",
        adaylar: problem_adaylari
      )
      return nil if problem_sonucu.nil?

      adimlar << problem_sonucu
      if fail_closed_tetiklendi_mi?(problem_sonucu)
        return fail_closed_ile_bitir(
          tur_no: tur_no,
          niyet: niyet,
          adimlar: adimlar,
          tetikleyen: problem_sonucu
        )
      end

      secilen_problem = TrizMatrisi.aday_bul(problem_adaylari, problem_sonucu.kullanici_id)

      # ADIM 3A: Bozulan Problemi / Çelişkiyi Seçme (Kullanıcı + Paralel System 1 Karar Modeli)
      celiski_adaylari = TrizMatrisi.celiski_adaylari
      celiski_sonucu = paralel_adim_yurut(
        adim_no: '3A',
        adim_etiketi: 'Adım 3A (Çelişki)',
        baslik: 'Bozulan Parametreyi (Mühendislik Çelişkisini) Seçin',
        aciklama: "'#{secilen_problem.fetch(:baslik)}' parametresini iyileştirirken ne bozulur / negatif etkilenir?",
        soru_id: 'bozulan_celiski',
        baglam: "Kullanıcı Niyeti: #{niyet}\nİyileştirilmek İstenen Parametre: #{secilen_problem.fetch(:baslik)} — #{secilen_problem.fetch(:aciklama)}",
        yonerge: 'Bu yazılım mühendisliği problemini çözerken veya bu parametreyi iyileştirirken TRIZ anlamında ' \
                 'en güçlü olasılıkla bozulacak / negatif etkilenecek mühendislik parametresini (çelişkiyi) seç. ' \
                 "Hiçbiri geçerli değilse 'other' seç.",
        adaylar: celiski_adaylari
      )
      return nil if celiski_sonucu.nil?

      adimlar << celiski_sonucu
      if fail_closed_tetiklendi_mi?(celiski_sonucu)
        return fail_closed_ile_bitir(
          tur_no: tur_no,
          niyet: niyet,
          adimlar: adimlar,
          tetikleyen: celiski_sonucu
        )
      end

      secilen_celiski = TrizMatrisi.aday_bul(celiski_adaylari, celiski_sonucu.kullanici_id)

      # ADIM 3B: TRIZ Çözüm Matrisinden Çözüm Adayını Seçme (Kullanıcı + Paralel System 1 Karar Modeli)
      cozum_adaylari = TrizMatrisi.cozum_adaylari(
        iyilestirilen: problem_sonucu.kullanici_id,
        bozulan: celiski_sonucu.kullanici_id
      )
      cozum_sonucu = paralel_adim_yurut(
        adim_no: '3B',
        adim_etiketi: 'Adım 3B (Çözüm)',
        baslik: 'TRIZ Yazılım Mühendisliği Çözüm Prensibini Seçin',
        aciklama: "'#{secilen_problem.fetch(:baslik)}' vs. '#{secilen_celiski.fetch(:baslik)}' çelişkisini hangi TRIZ prensibi aşar?",
        soru_id: 'triz_cozumu',
        baglam: "Kullanıcı Niyeti: #{niyet}\n" \
                "İyileştirilen Parametre: #{secilen_problem.fetch(:baslik)}\n" \
                "Bozulan Parametre (Çelişki): #{secilen_celiski.fetch(:baslik)}",
        yonerge: 'Verilen kullanıcı niyeti ve TRIZ mühendislik çelişkisini ödünleşimsiz (veya en düşük yan etkiyle) ' \
                 "aşacak en uygun yazılım mühendisliği TRIZ çözüm prensibini seç. Uygun çözüm yoksa 'other' seç.",
        adaylar: cozum_adaylari
      )
      return nil if cozum_sonucu.nil?

      adimlar << cozum_sonucu
      if fail_closed_tetiklendi_mi?(cozum_sonucu)
        return fail_closed_ile_bitir(
          tur_no: tur_no,
          niyet: niyet,
          adimlar: adimlar,
          tetikleyen: cozum_sonucu
        )
      end

      # ADIM 4: Oyunlaştırma ve Karne Çıktısı
      karne = KarneHesaplayici.karne_olustur(
        tur_no: tur_no,
        niyet: niyet,
        adimlar: adimlar,
        saglayici_etiketi: @decision_client.saglayici_etiketi
      )
      @ui.karne_yazdir(karne)
      karne
    end

    private

    def niyet_iste(tur_no)
      @ui.adim_basligi_yazdir(
        '1',
        "Niyet / Yazılım Mühendisliği Problemi Girişi (Tur ##{tur_no})",
        'Yaşadığınız yazılım/sistem mühendisliği darboğazını kendi cümlelerinizle yazın (Çıkış: q).'
      )
      @ui.ornek_niyetleri_yazdir(TrizMatrisi::ORNEK_NIYETLER)

      loop do
        @ui.istem_yazdir('Probleminiz / Niyetiniz: ')
        satir = @input.gets
        return nil if satir.nil?

        temiz = satir.delete_prefix("\uFEFF").strip
        return nil if CIKIS_KOMUTLARI.include?(temiz.downcase)

        if temiz.match?(/\A[hH][1-5]\z/)
          indeks = temiz[1].to_i - 1
          secilen_ornek = TrizMatrisi::ORNEK_NIYETLER.fetch(indeks)
          @ui.bilgi_yazdir("Hazır senaryo seçildi: \"#{secilen_ornek}\"")
          return secilen_ornek
        end

        return temiz unless temiz.empty?

        @ui.hata_yazdir('Lütfen boş olmayan bir problem/niyet cümlesi girin.')
      end
    end

    def paralel_adim_yurut(adim_no:, adim_etiketi:, baslik:, aciklama:, soru_id:, baglam:, yonerge:, adaylar:)
      criteria = TrizMatrisi.criteria_sozlugu(adaylar)

      # System 1 karar modeli arka planda (paralel iş parçacığında) hemen başlatılır;
      # kullanıcı seçim yaparken model cevabı ekranda kesinlikle gösterilmez.
      model_is_parcacigi = Thread.new do
        Thread.current.report_on_exception = false if Thread.current.respond_to?(:report_on_exception=)
        @decision_client.karar_ver(
          soru_id: soru_id,
          baglam: baglam,
          yonerge: yonerge,
          criteria: criteria
        )
      end

      @ui.adim_basligi_yazdir(adim_no, baslik, aciklama)
      @ui.adaylari_listele(adaylar)

      kullanici_id = secim_oku(adaylar)
      if kullanici_id.nil?
        model_is_parcacigi.kill
        return nil
      end

      model_yaniti = model_is_parcacigi.value

      KarneHesaplayici.adim_degerlendir(
        adim_etiketi: adim_etiketi,
        adaylar: adaylar,
        kullanici_id: kullanici_id,
        model_yaniti: model_yaniti
      )
    end

    def secim_oku(adaylar)
      ust_sinir = adaylar.size
      loop do
        @ui.istem_yazdir("Seçiminiz (1-#{ust_sinir}): ")
        girdi = @input.gets
        return nil if girdi.nil?

        temiz = girdi.delete_prefix("\uFEFF").strip
        return nil if CIKIS_KOMUTLARI.include?(temiz.downcase)

        if temiz.match?(/\A\d+\z/)
          indeks = temiz.to_i
          return adaylar.fetch(indeks - 1).fetch(:id) if indeks.between?(1, ust_sinir)
        end

        dogrudan_aday = TrizMatrisi.aday_bul(adaylar, temiz.downcase)
        return dogrudan_aday.fetch(:id) if dogrudan_aday

        @ui.hata_yazdir("Geçersiz giriş! Lütfen 1 ile #{ust_sinir} arasında bir sayı girin.")
      end
    end

    def fail_closed_tetiklendi_mi?(adim_sonucu)
      adim_sonucu.kullanici_id == TrizMatrisi::OTHER_ID || adim_sonucu.model_yaniti.fail_closed?
    end

    def fail_closed_ile_bitir(tur_no:, niyet:, adimlar:, tetikleyen:)
      model_other_yuzde = (tetikleyen.model_yaniti.aday_olasiligi(TrizMatrisi::OTHER_ID) * 100.0).round(1)
      aciklama = if tetikleyen.model_yaniti.fail_closed?
                   "System 1 karar modeli '#{tetikleyen.adim_etiketi}' aşamasında seçenek kümesinde güvenli bir karşılık " \
                     "bulamadı (other/none olasılığı: %#{model_other_yuzde}, en yüksek güven: " \
                     "%#{(tetikleyen.model_yaniti.guven * 100.0).round(1)}). Uydurma TRIZ önerisi üretmemek için " \
                     'akış fail-closed ilkesiyle güvenli biçimde sonlandırıldı.'
                 else
                   "Kullanıcı '#{tetikleyen.adim_etiketi}' aşamasında 'other/none' seçerek mevcut adayların " \
                     'problemi karşılamadığını belirtti; akış fail-closed kuralıyla durduruldu.'
                 end

      @ui.fail_closed_uyarisi_yazdir(aciklama)
      karne = KarneHesaplayici.karne_olustur(
        tur_no: tur_no,
        niyet: niyet,
        adimlar: adimlar,
        saglayici_etiketi: @decision_client.saglayici_etiketi,
        fail_closed_tetiklendi: true,
        fail_closed_aciklamasi: aciklama
      )
      @ui.karne_yazdir(karne)
      karne
    end

    def devam_edilsin_mi?
      @ui.istem_yazdir('Yeni bir mühendislik senaryosu ile yeni tura geçmek ister misiniz? [e/H]: ')
      yanit = @input.gets
      return false if yanit.nil?

      %w[e evet y yes].include?(yanit.delete_prefix("\uFEFF").strip.downcase)
    end
  end
end
