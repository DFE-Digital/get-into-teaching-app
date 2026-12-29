VCR.configure do |config|
  config.cassette_library_dir = "spec/vcr"
  config.hook_into :faraday
  config.configure_rspec_metadata!
  config.before_record do |i|
    i.response.body.force_encoding("UTF-8")
  end

  # Use global cassettes unless the test specifies a custom casette.
  # The method check lives inside the hook, not in a filter: VCR runs the after
  # hook for every request once any request has matched the filter, so filtering
  # out POSTs breaks them when they follow a GET.
  config.around_http_request do |request|
    if request.method == :get && VCR.turned_on? && VCR.cassettes.none?
      VCR.use_cassette(request.uri, &request)
    else
      request.proceed
    end
  end
end
