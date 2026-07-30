Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.active_support.report_deprecations = false
  config.cache_store = :memory_store
  config.log_tags = [:request_id]
  config.secret_key_base = ENV.fetch("SECRET_KEY_BASE")
  config.force_ssl = true
  config.assume_ssl = true
  config.hosts << ENV["RENDER_EXTERNAL_HOSTNAME"] if ENV["RENDER_EXTERNAL_HOSTNAME"].present?
  config.hosts << /.*\.onrender\.com/
end
