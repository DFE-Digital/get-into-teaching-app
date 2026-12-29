# Solid Cache expires old rows on a background thread after writes. In tests that
# thread shares the transactional test connection, which causes errors such as
# "message type 0x49 arrived from server while idle". Disable it for these specs.
RSpec.shared_context "without Solid Cache background expiry" do
  before { allow_any_instance_of(SolidCache::Store).to receive(:track_writes) }
end
