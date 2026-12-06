# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'

module YenilikAlgoritmasi
  # System 1 Karar Modelleri (TypeSafe Jev, OpenRouter Decisions Jev, Google Gemini Decision 1)
  # için sıfır harici bağımlılıklı (Net::HTTP + JSON) istemci.
  class DecisionClient
    class KararHatasi < StandardError; end
    class AnahtarEksikHatasi < KeyError; end
    class ApiHatasi < KararHatasi; end

    VARSAYILAN_FAIL_CLOSED_ESIGI = 0.40
    VARSAYILAN_ZAMAN_ASIMI_SN = 15

    SAGLAYICILAR = {
      typesafe: {
        ad: 'TypeSafe Jev (System One API)',
        env_anahtari: 'TYPESAFE_API_KEY',
        endpoint: 'https://api.typesafe.ai/v1/systemone',
        varsayilan_model: 'jev-latest',
        baglam_alani: 'state',
        yetki_tipi: :bearer
      }.freeze,
      openrouter: {
        ad: 'OpenRouter Decisions API (TypeSafe Jev)',
        env_anahtari: 'OPENROUTER_API_KEY',
        endpoint: 'https://openrouter.ai/api/alpha/decisions',
        varsayilan_model: 'typesafe/jev-1.14',
        baglam_alani: 'state',
        yetki_tipi: :bearer
      }.freeze,
      gemini: {
        ad: 'Google Gemini Decisions API (gemini-decision-1)',
        env_anahtari: 'GEMINI_API_KEY',
        endpoint: 'https://generativelanguage.googleapis.com/v1beta/decisions',
        varsayilan_model: 'gemini-decision-1',
        baglam_alani: 'input',
        yetki_tipi: :goog_header
      }.freeze
    }.freeze

    # Tek bir kapalı küme kararının kalibreli olasılıklarını ve hız ölçümünü taşıyan değer nesnesi.
    class KararYaniti
      attr_reader :soru_id, :secim, :guven, :olasiliklar, :gecikme_ms,
                  :model_adi, :saglayici, :girdi_token, :cikti_token, :fail_closed_esigi

      def initialize(
        soru_id:,
        secim:,
        guven:,
        olasiliklar:,
        gecikme_ms:,
        model_adi:,
        saglayici:,
        girdi_token: 0,
        cikti_token: 0,
        fail_closed_esigi: VARSAYILAN_FAIL_CLOSED_ESIGI
      )
        @soru_id = soru_id.to_s
        @secim = secim.to_s
        @guven = guven.to_f
        @olasiliklar = olasiliklar.transform_keys(&:to_s).transform_values(&:to_f).freeze
        @gecikme_ms = gecikme_ms.to_f
        @model_adi = model_adi.to_s
        @saglayici = saglayici.to_sym
        @girdi_token = girdi_token.to_i
        @cikti_token = cikti_token.to_i
        @fail_closed_esigi = fail_closed_esigi.to_f
        freeze
      end

      def sirali_adaylar
        @olasiliklar.sort_by { |aday_id, olasilik| [-olasilik, aday_id] }
      end

      def en_guclu_aday
        sirali_adaylar.first
      end

      def ikinci_guclu_aday
        sirali_adaylar[1]
      end

      def aday_olasiligi(aday_id)
        @olasiliklar.fetch(aday_id.to_s, 0.0)
      end

      def fail_closed?
        @secim == TrizMatrisi::OTHER_ID || @guven < @fail_closed_esigi
      end
    end

    # Gerçek ağ çağrılarını yürüten varsayılan Net::HTTP taşıyıcısı.
    class NetHttpTasiyici
      def post(uri:, headers:, body:, timeout_sn:)
        Net::HTTP.start(
          uri.host,
          uri.port,
          use_ssl: uri.scheme == 'https',
          open_timeout: timeout_sn,
          read_timeout: timeout_sn
        ) do |http|
          istek = Net::HTTP::Post.new(uri)
          headers.each { |baslik, deger| istek[baslik] = deger }
          istek.body = body
          yanit = http.request(istek)
          { kod: yanit.code.to_i, govde: yanit.body.to_s }
        end
      rescue SocketError, Timeout::Error, Errno::ECONNREFUSED, Errno::ECONNRESET, OpenSSL::SSL::SSLError => e
        raise ApiHatasi, "Ağ bağlantı hatası (#{uri.host}): #{e.message}"
      end
    end

    attr_reader :saglayici, :model, :endpoint_uri, :fail_closed_esigi

    def initialize(
      saglayici: nil,
      env: ENV,
      model: nil,
      endpoint: nil,
      http_transport: nil,
      timeout_sn: VARSAYILAN_ZAMAN_ASIMI_SN,
      fail_closed_esigi: VARSAYILAN_FAIL_CLOSED_ESIGI
    )
      @saglayici = saglayici_belirle(saglayici, env)
      yapilandirma = SAGLAYICILAR.fetch(@saglayici) do
        raise ArgumentError, "Desteklenmeyen karar modeli sağlayıcısı: #{@saglayici.inspect}"
      end

      @api_anahtari = anahtar_oku!(yapilandirma.fetch(:env_anahtari), env)
      @model = secilen_model(model, env, yapilandirma.fetch(:varsayilan_model))
      @endpoint_uri = URI.parse(endpoint || yapilandirma.fetch(:endpoint))
      @baglam_alani = yapilandirma.fetch(:baglam_alani)
      @yetki_tipi = yapilandirma.fetch(:yetki_tipi)
      @saglayici_adi = yapilandirma.fetch(:ad)
      @http_transport = http_transport || NetHttpTasiyici.new
      @timeout_sn = timeout_sn
      @fail_closed_esigi = fail_closed_esigi.to_f
    end

    def saglayici_etiketi
      "#{@saglayici_adi} [#{@model}]"
    end

    def karar_ver(soru_id:, baglam:, yonerge:, criteria:)
      dogrula_girdi!(soru_id: soru_id, baglam: baglam, yonerge: yonerge, criteria: criteria)

      soru_anahtari = soru_id.to_s
      normalize_criteria = criteria.transform_keys(&:to_s).transform_values(&:to_s)
      istek_govdesi = istek_govdesi_olustur(
        soru_anahtari: soru_anahtari,
        baglam: baglam.to_s,
        yonerge: yonerge.to_s,
        criteria: normalize_criteria
      )

      baslangic_ms = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
      ham_yanit = @http_transport.post(
        uri: @endpoint_uri,
        headers: istek_basliklari,
        body: JSON.generate(istek_govdesi),
        timeout_sn: @timeout_sn
      )
      bitis_ms = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
      olculen_ms = (bitis_ms - baslangic_ms).round(2)

      yanit_cozumle(
        ham_yanit: ham_yanit,
        soru_anahtari: soru_anahtari,
        aday_anahtarlari: normalize_criteria.keys,
        gecikme_ms: olculen_ms
      )
    end

    private

    def saglayici_belirle(acik_saglayici, env)
      return acik_saglayici.to_sym unless acik_saglayici.nil?

      if env.key?('DECISION_PROVIDER')
        secim = env.fetch('DECISION_PROVIDER').to_s.strip.downcase
        return secim.to_sym unless secim.empty?
      end

      bulunan = SAGLAYICILAR.find do |_kod, bilgi|
        env_adi = bilgi.fetch(:env_anahtari)
        env.key?(env_adi) && !env.fetch(env_adi).to_s.strip.empty?
      end

      bulunan ? bulunan.first : :gemini
    end

    def anahtar_oku!(env_anahtari, env)
      deger = env.fetch(env_anahtari).to_s.strip
      raise KeyError, "#{env_anahtari} boş olamaz." if deger.empty?

      deger
    rescue KeyError => e
      raise AnahtarEksikHatasi,
            "System 1 Karar API anahtarı bulunamadı (#{e.message}). " \
            'Lütfen ortam değişkenlerinden birini tanımlayın: ' \
            'TYPESAFE_API_KEY, OPENROUTER_API_KEY veya GEMINI_API_KEY.'
    end

    def secilen_model(acik_model, env, varsayilan)
      return acik_model.to_s unless acik_model.nil? || acik_model.to_s.strip.empty?

      if env.key?('DECISION_MODEL')
        ortam_modeli = env.fetch('DECISION_MODEL').to_s.strip
        return ortam_modeli unless ortam_modeli.empty?
      end

      varsayilan
    end

    def dogrula_girdi!(soru_id:, baglam:, yonerge:, criteria:)
      raise ArgumentError, 'soru_id boş olamaz.' if soru_id.to_s.strip.empty?
      raise ArgumentError, 'baglam boş olamaz.' if baglam.to_s.strip.empty?
      raise ArgumentError, 'yonerge boş olamaz.' if yonerge.to_s.strip.empty?
      raise ArgumentError, 'criteria en az 2 seçenek içeren Hash olmalıdır.' unless criteria.is_a?(Hash) && criteria.size >= 2
    end

    def istek_basliklari
      basliklar = {
        'Content-Type' => 'application/json',
        'Accept' => 'application/json'
      }

      case @yetki_tipi
      when :bearer
        basliklar['Authorization'] = "Bearer #{@api_anahtari}"
      when :goog_header
        basliklar['x-goog-api-key'] = @api_anahtari
      end

      basliklar
    end

    def istek_govdesi_olustur(soru_anahtari:, baglam:, yonerge:, criteria:)
      {
        'model' => @model,
        @baglam_alani => baglam,
        'questions' => {
          soru_anahtari => {
            'type' => 'choice',
            'instructions' => yonerge,
            'criteria' => criteria
          }
        }
      }
    end

    def yanit_cozumle(ham_yanit:, soru_anahtari:, aday_anahtarlari:, gecikme_ms:)
      durum_kodu = ham_yanit.fetch(:kod)
      ham_govde = ham_yanit.fetch(:govde).to_s

      unless (200..299).cover?(durum_kodu)
        raise ApiHatasi, "Karar API HTTP #{durum_kodu} hatası döndürdü: #{ham_govde[0, 300]}"
      end

      veri = JSON.parse(ham_govde)
      raise ApiHatasi, 'API yanıtı beklenen JSON nesnesi (Hash) formatında değil.' unless veri.is_a?(Hash)

      cevap = veri.dig('answers', soru_anahtari)
      raise ApiHatasi, "API yanıtında '#{soru_anahtari}' sorusu için karar bulunamadı." unless cevap.is_a?(Hash)

      if cevap['type'] == 'refusal'
        sebep = cevap['reason'] || 'Model karar vermeyi reddetti (refusal).'
        raise ApiHatasi, "System 1 modeli isteği reddetti: #{sebep}"
      end

      olasiliklar = olasiliklari_normalize_et(cevap['probabilities'], aday_anahtarlari, cevap['choice'])
      kazanan_aday, en_yuksek_olasilik = olasiliklar.max_by { |_aday, olasilik| olasilik }
      secilen = aday_anahtarlari.include?(cevap['choice'].to_s) ? cevap['choice'].to_s : kazanan_aday
      guven = (cevap['confidence'] || olasiliklar.fetch(secilen, en_yuksek_olasilik)).to_f

      kullanim = veri['usage'].is_a?(Hash) ? veri['usage'] : {}
      girdi_token = kullanim['input_tokens'] || kullanim['total_input_tokens'] || kullanim['prompt_tokens'] || 0
      cikti_token = kullanim['output_tokens'] || kullanim['total_output_tokens'] || kullanim['completion_tokens'] || 0

      KararYaniti.new(
        soru_id: soru_anahtari,
        secim: secilen,
        guven: guven,
        olasiliklar: olasiliklar,
        gecikme_ms: gecikme_ms,
        model_adi: veri['model'] || @model,
        saglayici: @saglayici,
        girdi_token: girdi_token,
        cikti_token: cikti_token,
        fail_closed_esigi: @fail_closed_esigi
      )
    rescue JSON::ParserError => e
      raise ApiHatasi, "Karar API yanıtı geçerli JSON değil: #{e.message}"
    end

    def olasiliklari_normalize_et(ham_olasiliklar, aday_anahtarlari, ham_secim)
      raise ApiHatasi, 'API yanıtında probabilities dağılımı eksik.' unless ham_olasiliklar.is_a?(Hash) && !ham_olasiliklar.empty?

      string_harita = ham_olasiliklar.transform_keys(&:to_s)
      tam_harita = aday_anahtarlari.to_h do |aday|
        deger = string_harita.fetch(aday, 0.0).to_f
        [aday, deger.negative? ? 0.0 : deger]
      end

      toplam = tam_harita.values.sum
      if toplam <= 0.0
        raise ApiHatasi, "API olasılık dağılımı toplamı sıfır (ham seçim: #{ham_secim.inspect})."
      end

      tam_harita.transform_values { |olasilik| (olasilik / toplam).round(6) }
    end
  end
end
