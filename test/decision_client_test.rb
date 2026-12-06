# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require_relative '../lib/triz_matrisi'
require_relative '../lib/decision_client'

class DecisionClientTest < Minitest::Test
  # Gerçek ağa çıkmadan istekleri kaydedip sahte JSON yanıt döndüren taşıyıcı.
  class SahteHttpTasiyici
    attr_reader :son_istek

    def initialize(kod: 200, govde_hash: nil, ham_govde: nil)
      @kod = kod
      @ham_govde = ham_govde || JSON.generate(govde_hash)
      @son_istek = nil
    end

    def post(uri:, headers:, body:, timeout_sn:)
      @son_istek = {
        uri: uri,
        headers: headers,
        body_json: JSON.parse(body),
        timeout_sn: timeout_sn
      }
      { kod: @kod, govde: @ham_govde }
    end
  end

  def test_api_anahtari_eksikse_env_fetch_uzerinden_hata_firlatir
    bos_env = {}
    hata = assert_raises(YenilikAlgoritmasi::DecisionClient::AnahtarEksikHatasi) do
      YenilikAlgoritmasi::DecisionClient.new(env: bos_env)
    end

    assert_kind_of KeyError, hata
    assert_includes hata.message, 'GEMINI_API_KEY'
  end

  def test_typesafe_jev_istek_ve_yanit_sozlesmesi_dogru_calisir
    sahte_yanit = {
      'model' => 'jev-1.14.0',
      'answers' => {
        'iyilestirilecek_problem' => {
          'type' => 'choice',
          'choice' => 'performans_hiz',
          'confidence' => 0.84,
          'probabilities' => {
            'performans_hiz' => 0.84,
            'olceklenebilirlik' => 0.11,
            'kod_modulerligi' => 0.02,
            'ai_uretim_akisi' => 0.01,
            'guvenilirlik_dogruluk' => 0.01,
            'other' => 0.01
          }
        }
      },
      'usage' => { 'input_tokens' => 132, 'output_tokens' => 0 }
    }

    tasiyici = SahteHttpTasiyici.new(govde_hash: sahte_yanit)
    sahte_env = { 'TYPESAFE_API_KEY' => 'test_only_dummy_token_degeri' }

    istemci = YenilikAlgoritmasi::DecisionClient.new(env: sahte_env, http_transport: tasiyici)
    assert_equal :typesafe, istemci.saglayici

    criteria = YenilikAlgoritmasi::TrizMatrisi.criteria_sozlugu(YenilikAlgoritmasi::TrizMatrisi.problem_adaylari)
    yanit = istemci.karar_ver(
      soru_id: 'iyilestirilecek_problem',
      baglam: 'Uygulamam çok yavaş açılıyor.',
      yonerge: 'Birincil problemi seç.',
      criteria: criteria
    )

    assert_equal 'https://api.typesafe.ai/v1/systemone', tasiyici.son_istek[:uri].to_s
    assert_equal 'Bearer test_only_dummy_token_degeri', tasiyici.son_istek[:headers]['Authorization']
    assert_equal 'Uygulamam çok yavaş açılıyor.', tasiyici.son_istek[:body_json]['state']
    assert_equal 'choice', tasiyici.son_istek[:body_json].dig('questions', 'iyilestirilecek_problem', 'type')

    assert_equal 'performans_hiz', yanit.secim
    assert_in_delta 0.84, yanit.aday_olasiligi('performans_hiz'), 0.001
    assert_equal ['olceklenebilirlik', 0.11], yanit.ikinci_guclu_aday
    assert_equal 0, yanit.cikti_token
    assert_operator yanit.gecikme_ms, :>=, 0.0
    refute yanit.fail_closed?
  end

  def test_gemini_decisions_api_istek_formati_input_ve_goog_header_kullanir
    sahte_yanit = {
      'answers' => {
        'triz_cozumu' => {
          'type' => 'choice',
          'choice' => 'other',
          'confidence' => 0.92,
          'probabilities' => {
            'onbellekleme' => 0.04,
            'paralellestirme' => 0.04,
            'other' => 0.92
          }
        }
      },
      'usage' => { 'total_input_tokens' => 98, 'total_output_tokens' => 0 }
    }

    tasiyici = SahteHttpTasiyici.new(govde_hash: sahte_yanit)
    sahte_env = { 'GEMINI_API_KEY' => 'test_only_gemini_dummy_anahtar' }

    istemci = YenilikAlgoritmasi::DecisionClient.new(env: sahte_env, http_transport: tasiyici)
    assert_equal :gemini, istemci.saglayici

    yanit = istemci.karar_ver(
      soru_id: 'triz_cozumu',
      baglam: 'Akşam yemeğinde ne pişirsem?',
      yonerge: 'Uygun TRIZ prensibini seç.',
      criteria: {
        'onbellekleme' => 'Cache',
        'paralellestirme' => 'Paralel',
        'other' => 'Kapsam dışı'
      }
    )

    assert_equal 'https://generativelanguage.googleapis.com/v1beta/decisions', tasiyici.son_istek[:uri].to_s
    assert_equal 'test_only_gemini_dummy_anahtar', tasiyici.son_istek[:headers]['x-goog-api-key']
    assert_equal 'Akşam yemeğinde ne pişirsem?', tasiyici.son_istek[:body_json]['input']
    assert yanit.fail_closed?, 'other seçildiğinde fail_closed? true dönmeli'
  end

  def test_http_hata_kodu_ve_bozuk_json_api_hatasi_firlatir
    hatali_tasiyici = SahteHttpTasiyici.new(kod: 401, ham_govde: '{"error":"unauthorized"}')
    istemci = YenilikAlgoritmasi::DecisionClient.new(
      env: { 'OPENROUTER_API_KEY' => 'test_only_or_anahtar' },
      http_transport: hatali_tasiyici
    )

    assert_raises(YenilikAlgoritmasi::DecisionClient::ApiHatasi) do
      istemci.karar_ver(
        soru_id: 'test',
        baglam: 'Test bağlamı',
        yonerge: 'Seçim yap',
        criteria: { 'a' => 'A seçeneği', 'b' => 'B seçeneği' }
      )
    end
  end

  def test_openrouter_jev_basarili_karar_ve_dusuk_guven_fail_closed_davranisi
    sahte_yanit = {
      'id' => 'gen-dec-123',
      'model' => 'typesafe/jev-1.14',
      'provider' => 'TypeSafe',
      'answers' => {
        'celiski' => {
          'type' => 'choice',
          'choice' => 'bellek_ve_maliyet',
          'confidence' => 0.34,
          'probabilities' => {
            'bellek_ve_maliyet' => 0.34,
            'disa_bagimlilik' => 0.33,
            'other' => 0.33
          }
        }
      },
      'usage' => { 'input_tokens' => 88, 'output_tokens' => 0 }
    }

    tasiyici = SahteHttpTasiyici.new(govde_hash: sahte_yanit)
    sahte_env = {
      'DECISION_PROVIDER' => 'openrouter',
      'OPENROUTER_API_KEY' => 'test_only_openrouter_anahtari'
    }

    istemci = YenilikAlgoritmasi::DecisionClient.new(env: sahte_env, http_transport: tasiyici)
    assert_equal :openrouter, istemci.saglayici

    yanit = istemci.karar_ver(
      soru_id: :celiski,
      baglam: 'Belirsiz sistem senaryosu',
      yonerge: 'Çelişkiyi seç',
      criteria: {
        bellek_ve_maliyet: 'Bellek artışı',
        disa_bagimlilik: 'Bağımlılık artışı',
        other: 'Hiçbiri'
      }
    )

    assert_equal 'https://openrouter.ai/api/alpha/decisions', tasiyici.son_istek[:uri].to_s
    assert_equal 'typesafe/jev-1.14', tasiyici.son_istek[:body_json]['model']
    assert yanit.fail_closed?, 'Güven eşiğinin (%40) altındaki kararda fail_closed? devreye girmeli'
  end

  def test_refusal_ve_gecersiz_json_yanitlari_yakalanir
    refusal_tasiyici = SahteHttpTasiyici.new(
      govde_hash: {
        'answers' => {
          'soru' => { 'type' => 'refusal', 'reason' => 'Güvenlik politikası' }
        }
      }
    )
    istemci = YenilikAlgoritmasi::DecisionClient.new(
      env: { 'GEMINI_API_KEY' => 'test_only_anahtar' },
      http_transport: refusal_tasiyici
    )

    assert_raises(YenilikAlgoritmasi::DecisionClient::ApiHatasi) do
      istemci.karar_ver(soru_id: 'soru', baglam: 'Test', yonerge: 'Seç', criteria: { 'a' => '1', 'b' => '2' })
    end

    bozuk_json_tasiyici = SahteHttpTasiyici.new(kod: 200, ham_govde: '{bozuk_json')
    istemci_bozuk = YenilikAlgoritmasi::DecisionClient.new(
      env: { 'GEMINI_API_KEY' => 'test_only_anahtar' },
      http_transport: bozuk_json_tasiyici
    )

    assert_raises(YenilikAlgoritmasi::DecisionClient::ApiHatasi) do
      istemci_bozuk.karar_ver(soru_id: 'soru', baglam: 'Test', yonerge: 'Seç', criteria: { 'a' => '1', 'b' => '2' })
    end
  end
end
