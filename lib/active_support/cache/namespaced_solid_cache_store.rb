require "solid_cache"

module ActiveSupport
  module Cache
    # All Solid Cache stores share one table, and SolidCache::Store#clear
    # truncates all of it, which would also wipe sessions. This store only
    # deletes the entries within its own namespace.
    class NamespacedSolidCacheStore < SolidCache::Store
      def clear(_options = nil)
        raise ArgumentError, "a namespace is required to clear this store" if namespace_prefix.blank?

        writing_all(failsafe: :clear, failsafe_returning: nil) do
          SolidCache::Entry
            .where(key: namespace_prefix...namespace_prefix_upper_bound)
            .in_batches
            .delete_all
        end
      end

    private

      def namespace_prefix
        namespace = options[:namespace]
        namespace = namespace.call if namespace.respond_to?(:call)
        "#{namespace}:".b if namespace.present?
      end

      # The prefix ends in ":", so incrementing it gives the first key after the namespace.
      def namespace_prefix_upper_bound
        namespace_prefix.dup.tap { |bound| bound.setbyte(-1, bound.getbyte(-1) + 1) }
      end
    end
  end
end
