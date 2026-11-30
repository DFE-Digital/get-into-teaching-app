require "rails_helper"
require "active_support/cache/namespaced_solid_cache_store"

RSpec.describe ActiveSupport::Cache::NamespacedSolidCacheStore do
  subject(:store) { described_class.new(namespace: "GIT-API") }

  let(:other_store) { ActiveSupport::Cache.lookup_store(:solid_cache_store, namespace: "GIT-SESSION") }

  after { SolidCache::Entry.delete_all }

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

    it "raises without a namespace" do
      expect { described_class.new(namespace: nil).clear }.to raise_error(ArgumentError)
    end
  end
end
