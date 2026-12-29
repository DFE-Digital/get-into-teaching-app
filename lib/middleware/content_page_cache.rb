module Middleware
  class ContentPageCache
    def initialize(app, path, **options)
      @app = app
      @static = ActionDispatch::Static.new(app, path, **options)
    end

    def call(env)
      # Bypass existing cached files as well as preventing new cache writes.
      path = env["PATH_INFO"]
      if Cms::Routing.preview_path?(path) || Cms::Routing.enabled_for?(path)
        @app.call(env)
      else
        @static.call(env)
      end
    end
  end
end
