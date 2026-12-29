class AddKeyIndexToSolidCacheEntries < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  # Lets NamespacedSolidCacheStore#clear delete a namespace with an index range scan.
  def change
    add_index :solid_cache_entries, :key, algorithm: :concurrently, if_not_exists: true
  end
end
