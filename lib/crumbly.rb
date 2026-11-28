# frozen_string_literal: true

require "active_support"
require "active_support/core_ext/class/attribute"
require "active_support/core_ext/class/subclasses"
require "active_support/core_ext/module/introspection"
require "active_support/core_ext/string/inflections"
require "i18n"

require_relative "crumbly/version"
require_relative "crumbly/errors"
require_relative "crumbly/crumb"
require_relative "crumbly/level"
require_relative "crumbly/trail"
require_relative "crumbly/json_ld"
require_relative "crumbly/controller"
require_relative "crumbly/view_helpers"
require_relative "crumbly/railtie" if defined?(Rails::Railtie)

module Crumbly
  # Prism, which the verifier parses crumbs with, is only loaded by verify!: production never runs it.
  autoload :Verifier, File.expand_path("crumbly/verifier", __dir__)

  class << self
    attr_writer :routes, :raise_on_unknown_crumb, :raise_on_relative_url, :raise_on_unsafe_url

    def routes
      @routes || (Rails.application&.routes if defined?(Rails.application))
    end

    def raise_on_unknown_crumb?
      return @raise_on_unknown_crumb unless @raise_on_unknown_crumb.nil?

      !production?
    end

    def raise_on_relative_url?
      return @raise_on_relative_url unless @raise_on_relative_url.nil?

      !production?
    end

    def raise_on_unsafe_url?
      return @raise_on_unsafe_url unless @raise_on_unsafe_url.nil?

      !production?
    end

    # Raises InvalidTrail with every problem found, and returns the dead crumbs ("Admin::Breadcrumbs#drafts").
    def verify!(trail_classes: nil, routes: Crumbly.routes, sources: default_sources)
      Rails.application.eager_load! if trail_classes.nil? && defined?(Rails.application) && Rails.application
      Verifier.new(trail_classes: trail_classes || Trail.descendants, routes:, sources:).call
    end

    # Admin::OrdersController reads Admin::Breadcrumbs, then ::Breadcrumbs, unless it calls breadcrumbs_with.
    def trail_class_for(controller_class)
      explicit_trail_class = controller_class.try(:breadcrumbs_class)
      return explicit_trail_class if explicit_trail_class

      namespace = controller_class.module_parent
      loop do
        trail_class = namespace.const_get(:Breadcrumbs, false) if namespace.const_defined?(:Breadcrumbs, false)
        return trail_class if trail_class.is_a?(Class) && trail_class < Trail
        break if namespace == Object

        namespace = namespace.module_parent
      end
      namespace = controller_class.module_parent
      trail_class_name = (namespace == Object) ? "Breadcrumbs" : "#{namespace}::Breadcrumbs"
      raise MissingTrail, "#{controller_class} has no breadcrumbs: define #{trail_class_name} " \
                          "(a Crumbly::Trail) or call breadcrumbs_with in the controller"
    end

    private

    def default_sources
      return [] unless defined?(Rails.root) && Rails.root

      [Rails.root.join("app/views"), Rails.root.join("app/controllers")]
    end

    def production?
      defined?(Rails.env) && Rails.env.production?
    end
  end
end
