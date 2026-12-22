module Middleware
  class ContentPageCache
    def initialize(app, path, **options)
      @app = app
      @static = ActionDispatch::Static.new(app, path, **options)
    end

    def call(env)
      # Bypass existing cached files as well as preventing new cache writes.
      Cms::Routing.enabled_for?(env["PATH_INFO"]) ? @app.call(env) : @static.call(env)
    end
  end
end
