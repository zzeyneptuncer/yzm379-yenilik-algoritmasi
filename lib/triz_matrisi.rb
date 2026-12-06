# frozen_string_literal: true

module YenilikAlgoritmasi
  # Altshuller'in 39x39 TRIZ Çelişki Matrisi ve 40 Yenilikçi Prensibinin
  # modern Yazılım ve Yapay Zekâ Mühendisliğine uyarlanmış deterministik modeli.
  class TrizMatrisi
    OTHER_ID = 'other'

    PROBLEMLER = [
      {
        id: 'performans_hiz',
        baslik: 'Performans ve Yanıt Hızı',
        triz_kodu: 'TRIZ #9 (Hız)',
        aciklama: 'Uygulama, sorgu veya API uçlarının yavaş çalışması; yüksek gecikme (latency) darboğazı.'
      }.freeze,
      {
        id: 'ai_uretim_akisi',
        baslik: 'Üretim Hızı ve Kod Teslim Akışı',
        triz_kodu: 'TRIZ #39 (Üretkenlik)',
        aciklama: 'AI veya geliştirici ekibin yüksek hızda ürettiği kodun inceleme, doğrulama ve teslimat darboğazı.'
      }.freeze,
      {
        id: 'kod_modulerligi',
        baslik: 'Kod Tekrarını Azaltma ve Modülerlik',
        triz_kodu: 'TRIZ #33 (Kullanım Kolaylığı / DRY)',
        aciklama: 'Aynı iş mantığının farklı servis veya dosyalarda kopyalanması; ortak soyutlama eksikliği.'
      }.freeze,
      {
        id: 'olceklenebilirlik',
        baslik: 'Ölçeklenebilirlik ve Eşzamanlı Kapasite',
        triz_kodu: 'TRIZ #26 (Kapasite / Miktar)',
        aciklama: 'Artan kullanıcı trafiği, kuyruk yükü veya veri hacmi altında sistemin tıkanması.'
      }.freeze,
      {
        id: 'guvenilirlik_dogruluk',
        baslik: 'Güvenilirlik ve Tip/Şema Doğruluğu',
        triz_kodu: 'TRIZ #27 (Güvenilirlik)',
        aciklama: 'Çalışma zamanı çökmeleri, şema dışı hatalı AI çıktıları (halüsinasyon) ve kırılgan entegrasyonlar.'
      }.freeze
    ].freeze

    CELISKILER = [
      {
        id: 'bellek_ve_maliyet',
        baslik: 'Bellek (RAM) ve Altyapı Maliyeti Artışı',
        triz_kodu: 'TRIZ #2 / #19 (Ağırlık ve Enerji Harcaması)',
        aciklama: 'Hız veya kapasite kazanmak için bellek tüketiminin, CPU yükünün ve bulut faturasının şişmesi.'
      }.freeze,
      {
        id: 'inceleme_ve_hakimiyet',
        baslik: 'Code Review Darboğazı ve Teknik Hakimiyet Kaybı',
        triz_kodu: 'TRIZ #37 (Kontrol ve Ölçüm Zorluğu)',
        aciklama: 'Üretilen kod veya karar hacminin insan inceleme hızını aşması, ekip içi mimari hakimiyetin erimesi.'
      }.freeze,
      {
        id: 'disa_bagimlilik',
        baslik: 'Dışa Bağımlılık ve Mimari Karmaşıklık',
        triz_kodu: 'TRIZ #36 (Aygıt Karmaşıklığı)',
        aciklama: 'Üçüncü parti kütüphane/servis bağımlılığının, tedarik zinciri riskinin ve sıkı bağlılığın (coupling) artması.'
      }.freeze,
      {
        id: 'veri_tutarliligi_gecikme',
        baslik: 'Veri Tutarlılığı (Consistency) veya Ek Gecikme',
        triz_kodu: 'TRIZ #28 (Ölçüm Doğruluğu / Gecikme)',
        aciklama: 'Bayat veri (stale cache) okuma riski ya da ek güvenlik/doğrulama katmanları yüzünden yanıt süresinin uzaması.'
      }.freeze,
      {
        id: 'bakim_ve_test_yuku',
        baslik: 'Bakım, Hata Ayıklama ve Test Zorluğu',
        triz_kodu: 'TRIZ #38 (Otomasyon Karmaşıklığı)',
        aciklama: 'Eşzamanlılık (race condition), soyutlama katmanları ve dağıtık akışlar nedeniyle hata ayıklamanın zorlaşması.'
      }.freeze
    ].freeze

    COZUM_HAVUZU = {
      'onbellekleme' => {
        id: 'onbellekleme',
        baslik: 'Önbellekleme (Akıllı Cache & Olay Tabanlı Invalidation)',
        triz_kodu: 'TRIZ #10 (Önceden Eylem / Preliminary Action)',
        aciklama: 'Sık okunan hesaplamaları TTL ve olay güdümlü geçersiz kılma ile bellekte hazır tutarak gecikmeyi düşürür.'
      }.freeze,
      'paralellestirme' => {
        id: 'paralellestirme',
        baslik: 'Paralelleştirme (Eşzamanlı İş Parçacığı / Dağıtık Koşum)',
        triz_kodu: 'TRIZ #5 (Birleştirme ve Paralellik)',
        aciklama: 'Bağımsız alt görevleri eşzamanlı çalıştırarak toplam bekleme süresini en yavaş alt adıma indirger.'
      }.freeze,
      'kademeli_dogrulama' => {
        id: 'kademeli_dogrulama',
        baslik: 'Kademeli Doğrulama (Otomatik Harness + Risk Tabanlı İnceleme)',
        triz_kodu: 'TRIZ #15 & #23 (Dinamiklik ve Geri Bildirim)',
        aciklama: 'Statik analiz, birim test kancası (bin/kontrol) ve risk skorlamasıyla rutin kodları otomatik doğrulayıp insan incelemesini kritik parçalara odaklar.'
      }.freeze,
      'soyutlama' => {
        id: 'soyutlama',
        baslik: 'Soyutlama (Port & Adapter / İnce İç Çekirdek)',
        triz_kodu: 'TRIZ #1 & #24 (Bölümleme ve Aracı)',
        aciklama: 'Ağır dış paketler yerine standart kütüphane üzerinde temiz arayüz sınırları tanımlayarak kod tekrarını bağımlılık yaratmadan çözer.'
      }.freeze,
      'asenkron_kuyruk' => {
        id: 'asenkron_kuyruk',
        baslik: 'Asenkron Kuyruk (Arka Plan İşçileri ve Geri Basınç)',
        triz_kodu: 'TRIZ #20 (Sürekli Faydalı Etki / Tembel Yürütme)',
        aciklama: 'Kritik olmayan ağır işleri ana istek yolundan ayırıp kuyruğa alarak ani trafik artışlarını (spike) sönümler.'
      }.freeze,
      'system1_karar_kapisi' => {
        id: 'system1_karar_kapisi',
        baslik: 'System 1 Karar Kapısı (Kalibreli Olasılık ve Fail-Closed Yönlendirme)',
        triz_kodu: 'TRIZ #2 (Ayırma / Taking Out)',
        aciklama: 'Ağır metin üretimi yerine kapalı seçenek kümesinde ~100 ms kalibreli karar modeli kullanarak hem hızı hem tip güvenliğini korur.'
      }.freeze,
      'devre_kesici' => {
        id: 'devre_kesici',
        baslik: 'Devre Kesici ve Kademeli Bozulma (Circuit Breaker & Graceful Degradation)',
        triz_kodu: 'TRIZ #11 (Önceden Yastıklama)',
        aciklama: 'Dış bağımlılık veya alt servis yavaşladığında zincirleme çökmeyi önleyerek güvenli varsayılan yanıt döndürür.'
      }.freeze,
      'degismez_veri_akisi' => {
        id: 'degismez_veri_akisi',
        baslik: 'Değişmez Veri Yapıları (Immutability & Saf Fonksiyonlar)',
        triz_kodu: 'TRIZ #35 (Parametre/Durum Değişimi)',
        aciklama: 'Paylaşılan durumu (shared mutable state) ortadan kaldırarak paralel çalışmada yarış koşullarını ve test zorluğunu sıfırlar.'
      }.freeze
    }.freeze

    OTHER_SECENEKLERI = {
      problem: {
        id: OTHER_ID,
        baslik: 'Diğer / Kapsam Dışı (other/none — Fail-Closed)',
        triz_kodu: 'Fail-Closed Sınır Kapısı',
        aciklama: 'Girilen niyet yukarıdaki 5 yazılım mühendisliği probleminden hiçbirine uymuyor veya alan dışı.'
      }.freeze,
      celiski: {
        id: OTHER_ID,
        baslik: 'Diğer / Uygun Çelişki Yok (other/none — Fail-Closed)',
        triz_kodu: 'Fail-Closed Sınır Kapısı',
        aciklama: 'Bu iyileştirme senaryosunda yukarıdaki negatif etkilerden hiçbiri anlamlı biçimde oluşmuyor.'
      }.freeze,
      cozum: {
        id: OTHER_ID,
        baslik: 'Diğer / Uygun TRIZ Çözümü Yok (other/none — Fail-Closed)',
        triz_kodu: 'Fail-Closed Sınır Kapısı',
        aciklama: 'Sunulan TRIZ çözüm prensiplerinden hiçbiri bu çelişkiyi güvenli biçimde çözmüyor.'
      }.freeze
    }.freeze

    # 5x5 Yazılım Mühendisliği TRIZ Çelişki Matrisi:
    # Her [iyilestirilen][bozulan] hücresi en güçlü 5 TRIZ çözüm adayının sırasını belirler.
    CELISKI_MATRISI = {
      'performans_hiz' => {
        'bellek_ve_maliyet' => %w[onbellekleme asenkron_kuyruk paralellestirme system1_karar_kapisi soyutlama].freeze,
        'inceleme_ve_hakimiyet' => %w[kademeli_dogrulama soyutlama system1_karar_kapisi onbellekleme degismez_veri_akisi].freeze,
        'disa_bagimlilik' => %w[soyutlama onbellekleme devre_kesici paralellestirme system1_karar_kapisi].freeze,
        'veri_tutarliligi_gecikme' => %w[onbellekleme asenkron_kuyruk degismez_veri_akisi paralellestirme system1_karar_kapisi].freeze,
        'bakim_ve_test_yuku' => %w[degismez_veri_akisi paralellestirme onbellekleme soyutlama kademeli_dogrulama].freeze
      }.freeze,
      'ai_uretim_akisi' => {
        'bellek_ve_maliyet' => %w[system1_karar_kapisi kademeli_dogrulama onbellekleme asenkron_kuyruk paralellestirme].freeze,
        'inceleme_ve_hakimiyet' => %w[kademeli_dogrulama soyutlama system1_karar_kapisi degismez_veri_akisi paralellestirme].freeze,
        'disa_bagimlilik' => %w[soyutlama kademeli_dogrulama devre_kesici system1_karar_kapisi degismez_veri_akisi].freeze,
        'veri_tutarliligi_gecikme' => %w[system1_karar_kapisi kademeli_dogrulama asenkron_kuyruk onbellekleme devre_kesici].freeze,
        'bakim_ve_test_yuku' => %w[kademeli_dogrulama degismez_veri_akisi soyutlama system1_karar_kapisi paralellestirme].freeze
      }.freeze,
      'kod_modulerligi' => {
        'bellek_ve_maliyet' => %w[soyutlama degismez_veri_akisi onbellekleme paralellestirme kademeli_dogrulama].freeze,
        'inceleme_ve_hakimiyet' => %w[soyutlama kademeli_dogrulama degismez_veri_akisi system1_karar_kapisi paralellestirme].freeze,
        'disa_bagimlilik' => %w[soyutlama devre_kesici degismez_veri_akisi kademeli_dogrulama onbellekleme].freeze,
        'veri_tutarliligi_gecikme' => %w[soyutlama asenkron_kuyruk onbellekleme devre_kesici degismez_veri_akisi].freeze,
        'bakim_ve_test_yuku' => %w[soyutlama degismez_veri_akisi kademeli_dogrulama devre_kesici paralellestirme].freeze
      }.freeze,
      'olceklenebilirlik' => {
        'bellek_ve_maliyet' => %w[asenkron_kuyruk onbellekleme paralellestirme system1_karar_kapisi devre_kesici].freeze,
        'inceleme_ve_hakimiyet' => %w[kademeli_dogrulama asenkron_kuyruk soyutlama devre_kesici paralellestirme].freeze,
        'disa_bagimlilik' => %w[devre_kesici asenkron_kuyruk soyutlama onbellekleme paralellestirme].freeze,
        'veri_tutarliligi_gecikme' => %w[asenkron_kuyruk onbellekleme degismez_veri_akisi paralellestirme devre_kesici].freeze,
        'bakim_ve_test_yuku' => %w[degismez_veri_akisi asenkron_kuyruk paralellestirme devre_kesici kademeli_dogrulama].freeze
      }.freeze,
      'guvenilirlik_dogruluk' => {
        'bellek_ve_maliyet' => %w[system1_karar_kapisi kademeli_dogrulama devre_kesici onbellekleme asenkron_kuyruk].freeze,
        'inceleme_ve_hakimiyet' => %w[kademeli_dogrulama system1_karar_kapisi degismez_veri_akisi soyutlama devre_kesici].freeze,
        'disa_bagimlilik' => %w[devre_kesici soyutlama system1_karar_kapisi kademeli_dogrulama degismez_veri_akisi].freeze,
        'veri_tutarliligi_gecikme' => %w[system1_karar_kapisi onbellekleme kademeli_dogrulama devre_kesici asenkron_kuyruk].freeze,
        'bakim_ve_test_yuku' => %w[kademeli_dogrulama degismez_veri_akisi system1_karar_kapisi devre_kesici soyutlama].freeze
      }.freeze
    }.freeze

    ORNEK_NIYETLER = [
      'Uygulamam çok yavaş, ürün listeleme API ucu her istekte veritabanını yoruyor ve 2 saniye sürüyor.',
      'AI ajanlarıyla günde 10.000 satır kod üretiyoruz; code review darboğaz oldu ve ekibin teknik hakimiyeti eriyor.',
      'Kod tekrarını azaltmak için her mikroservise harici paketler ekledik ama üçüncü parti bağımlılık cehennemi oluştu.',
      'Kampanya anında eşzamanlı 50.000 sipariş geldiğinde senkron ödeme/bildirim hattımız kilitleniyor.',
      'Müşteri destek yönlendirmesinde sohbet LLM kullanıyoruz; hem 7 saniye sürüyor hem de bazen bozuk JSON uyduruyor.'
    ].freeze

    class << self
      def problem_adaylari
        PROBLEMLER + [OTHER_SECENEKLERI.fetch(:problem)]
      end

      def celiski_adaylari
        CELISKILER + [OTHER_SECENEKLERI.fetch(:celiski)]
      end

      def cozum_adaylari(iyilestirilen:, bozulan:)
        iyilestirilen_anahtar = iyilestirilen.to_s
        bozulan_anahtar = bozulan.to_s

        satir = CELISKI_MATRISI.fetch(iyilestirilen_anahtar) do
          raise ArgumentError, "Tanımsız iyileştirilecek problem anahtarı: #{iyilestirilen_anahtar.inspect}"
        end

        cozum_idleri = satir.fetch(bozulan_anahtar) do
          raise ArgumentError, "Tanımsız çelişki anahtarı: #{bozulan_anahtar.inspect}"
        end

        secilen_cozumler = cozum_idleri.map { |cozum_id| COZUM_HAVUZU.fetch(cozum_id) }
        secilen_cozumler + [OTHER_SECENEKLERI.fetch(:cozum)]
      end

      def criteria_sozlugu(adaylar)
        adaylar.to_h do |aday|
          id = aday.fetch(:id)
          baslik = aday.fetch(:baslik)
          triz_kodu = aday.fetch(:triz_kodu)
          aciklama = aday.fetch(:aciklama)
          [id, "#{baslik} [#{triz_kodu}]: #{aciklama}"]
        end
      end

      def aday_bul(adaylar, aranan_id)
        hedef = aranan_id.to_s
        adaylar.find { |aday| aday[:id] == hedef }
      end

      def gecerli_id?(adaylar, aranan_id)
        !aday_bul(adaylar, aranan_id).nil?
      end
    end
  end
end
