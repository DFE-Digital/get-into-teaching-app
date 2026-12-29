require "rails_helper"
require "active_support/cache/namespaced_solid_cache_store"
require_relative "../../../support/solid_cache_support"

RSpec.describe ActiveSupport::Cache::NamespacedSolidCacheStore do
  include_context "without Solid Cache background expiry"

  subject(:store) { described_class.new(namespace: "GIT-API") }

  let(:other_store) { ActiveSupport::Cache.lookup_store(:solid_cache_store, namespace: "GIT-SESSION") }

  after { SolidCache::Entry.delete_all }

  it "reads and writes like a regular Solid Cache store" do
    store.write("key", { "a" => 1 }, expires_in: 1.day)

    expect(store.read("key")).to eq({ "a" => 1 })
    expect(SolidCache::Entry.count).to eq(1)
  end

  describe "#clear" do
    before do
      store.write("api-response", "cached")
      store.write("x" * 2_000, "long key")
      other_store.write("session-id", "session data")
    end

    it "removes only entries in its own namespace" do
      store.clear

      expect(store.read("api-response")).to be_nil
      expect(store.read("x" * 2_000)).to be_nil
      expect(other_store.read("session-id")).to eq("session data")
      expect(SolidCache::Entry.count).to eq(1)
    end

    it "does not remove namespaces that merely share a prefix or sort next to it" do
      neighbours = %w[GIT GIT-AP GIT-API-2 GIT-APIX GIT-APJ].index_with do |namespace|
        ActiveSupport::Cache.lookup_store(:solid_cache_store, namespace: namespace).tap { |s| s.write("key", namespace) }
      end

      store.clear

      neighbours.each { |namespace, neighbour| expect(neighbour.read("key")).to eq(namespace) }
    end

    it "removes more entries than fit in one delete batch" do
      store.write_multi(1_100.times.index_with { |i| "value-#{i}" }.transform_keys { |i| "bulk-#{i}" })

      store.clear

      expect(SolidCache::Entry.count).to eq(1)
    end

    it "is safe to call when the namespace is empty" do
      store.clear

      expect { store.clear }.not_to raise_error
    end

    it "supports a namespace given as a callable" do
      dynamic = described_class.new(namespace: -> { "GIT-API" })
      dynamic.write("proc-key", "value")

      dynamic.clear

      expect(dynamic.read("proc-key")).to be_nil
      expect(other_store.read("session-id")).to eq("session data")
    end

    it "raises when there is no namespace, rather than clearing everything" do
      unnamespaced = described_class.new(namespace: nil)

      expect { unnamespaced.clear }.to raise_error(ArgumentError, /namespace is required/)
      expect(SolidCache::Entry.count).to eq(3)
    end
  end
end
