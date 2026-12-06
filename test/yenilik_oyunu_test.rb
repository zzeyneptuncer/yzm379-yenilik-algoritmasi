# frozen_string_literal: true

require 'minitest/autorun'
require 'stringio'
require_relative '../lib/yenilik_oyunu'

class YenilikOyunuTest < Minitest::Test
  Yanit = YenilikAlgoritmasi::DecisionClient::KararYaniti

  # Ağsız CLI entegrasyon testi için deterministik sahte karar istemcisi.
  class SahteKararIstemcisi
    attr_reader :cagrilar

    def initialize(senaryo_yanitlari)
      @senaryo_yanitlari = senaryo_yanitlari
      @cagrilar = []
    end

    def saglayici_etiketi
      'Sahte System 1 Motoru [jev-test]'
    end

    def karar_ver(soru_id:, baglam:, yonerge:, criteria:)
      raise ArgumentError, 'Boş bağlam!' if baglam.to_s.strip.empty?
      raise ArgumentError, 'Boş yönerge!' if yonerge.to_s.strip.empty?
      raise ArgumentError, 'Criteria Hash olmalı!' unless criteria.is_a?(Hash)

      @cagrilar << { soru_id: soru_id, baglam: baglam, criteria_boyutu: criteria.size }
      kayit = @senaryo_yanitlari.shift || raise('Beklenmeyen ek API çağrısı!')
      Yanit.new(
        soru_id: soru_id,
        secim: kayit.fetch(:secim),
        guven: kayit.fetch(:olasiliklar).fetch(kayit.fetch(:secim)),
        olasiliklar: kayit.fetch(:olasiliklar),
        gecikme_ms: kayit.fetch(:gecikme_ms, 138.5),
        model_adi: 'jev-test',
        saglayici: :typesafe,
        girdi_token: 110,
        cikti_token: 0
      )
    end
  end

  def test_tam_4_adimli_akis_ve_coklu_tur_destegi_sorunsuz_calisir
    yanitlar = [
      # Tur 1: AI ile 10.000 satır kod üretimi senaryosu
      {
        secim: 'ai_uretim_akisi',
        olasiliklar: { 'ai_uretim_akisi' => 0.88, 'guvenilirlik_dogruluk' => 0.08, 'other' => 0.04 },
        gecikme_ms: 142.3
      },
      {
        secim: 'inceleme_ve_hakimiyet',
        olasiliklar: { 'inceleme_ve_hakimiyet' => 0.86, 'bakim_ve_test_yuku' => 0.10, 'other' => 0.04 },
        gecikme_ms: 156.7
      },
      {
        secim: 'kademeli_dogrulama',
        olasiliklar: { 'kademeli_dogrulama' => 0.80, 'paralellestirme' => 0.15, 'soyutlama' => 0.05 },
        gecikme_ms: 131.0
      },
      # Tur 2: Kapsam dışı niyet -> Fail-Closed senaryosu
      {
        secim: 'other',
        olasiliklar: { 'other' => 0.94, 'performans_hiz' => 0.06 },
        gecikme_ms: 112.4
      }
    ]

    # Tur 1 girdileri: Niyet -> 2 (ai_uretim_akisi) -> 2 (inceleme_ve_hakimiyet) -> 5 (paralellestirme: 2 ceza) -> 'e' (devam)
    # Tur 2 girdileri: Niyet -> 6 (other: fail-closed korundu) -> 'h' (bitir)
    girdi_metni = [
      'AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu.',
      '2',
      '2',
      '5',
      'e',
      'Bugün akşam ne yemek pişirsem?',
      '6',
      'h'
    ].join("\n") + "\n"

    girdi = StringIO.new(girdi_metni)
    cikti = StringIO.new

    oyun = YenilikAlgoritmasi::YenilikOyunu.new(
      decision_client: SahteKararIstemcisi.new(yanitlar),
      input: girdi,
      output: cikti,
      renkli: false,
      coklu_tur: true
    )

    karneler = oyun.baslat
    ekran = cikti.string

    assert_equal 2, karneler.size

    # Tur 1 doğrulaması
    refute karneler[0].fail_closed?
    assert_equal 2, karneler[0].toplam_ceza
    assert_includes ekran, 'Model %80 Kademeli Doğrulama dedi (2. güçlü: %15 Paralelleştirme). Sen Paralelleştirme dedin → 2 ceza puanı.'
    assert_includes ekran, 'System 2 LLM Referans Süresi'

    # Tur 2 (Fail-Closed) ve Çoklu Tur Özeti doğrulaması
    assert karneler[1].fail_closed?
    assert_equal 0, karneler[1].toplam_ceza
    assert_includes ekran, 'FAIL-CLOSED GÜVENLİK KAPISI DEVREYE GİRDİ'
    assert_includes ekran, 'ÇOKLU TUR OTURUM ÖZETİ'

    # Adım 4 öncesinde modelin olasılık cevabının kullanıcıya sızdırılmadığının doğrulaması
    karne_oncesi_ekran = ekran.split('ADIM 4 — OYUNLAŞTIRILMIŞ TRIZ & SYSTEM 1 KARNESİ').first
    refute_includes karne_oncesi_ekran, 'Model %88', 'Karne öncesinde modelin cevabı kullanıcıya gösterilmemelidir!'
    refute_includes karne_oncesi_ekran, 'Model %86', 'Karne öncesinde modelin cevabı kullanıcıya gösterilmemelidir!'
  end

  def test_hazir_senaryo_secimi_hatali_girdi_kurtarma_ve_fail_closed_ihlali
    yanitlar = [
      {
        secim: 'other',
        olasiliklar: { 'other' => 0.91, 'performans_hiz' => 0.09 },
        gecikme_ms: 109.2
      }
    ]

    # Boş niyet -> H1 hazır senaryosu -> geçersiz '99' -> '1' (model 'other' dediği için 5 ceza puanı fail-closed ihlali)
    girdi = StringIO.new("\nH1\n99\n1\n")
    cikti = StringIO.new

    oyun = YenilikAlgoritmasi::YenilikOyunu.new(
      decision_client: SahteKararIstemcisi.new(yanitlar),
      input: girdi,
      output: cikti,
      renkli: false,
      coklu_tur: false
    )

    karneler = oyun.baslat
    ekran = cikti.string

    assert_equal 1, karneler.size
    assert karneler.first.fail_closed?
    assert_equal 5, karneler.first.toplam_ceza
    assert_includes ekran, 'Lütfen boş olmayan bir problem/niyet cümlesi girin.'
    assert_includes ekran, 'Geçersiz giriş! Lütfen 1 ile 6 arasında bir sayı girin.'
    assert_includes ekran, '5 ceza puanı'
  end
end
