require 'delegate'
require 'arbo/element/builder_methods'
require 'arbo/element/proxy'
require 'arbo/element_collection'

module Arbo

  class Element
    include BuilderMethods

    # The context passed to a deprecated override of render_in for an element
    # within a tree: the Arbo context, with the buffer being rendered to as
    # its output buffer.
    #
    # @api private
    class LegacyRenderContext < SimpleDelegator
      attr_reader :output_buffer

      def initialize(arbo_context, output_buffer)
        super(arbo_context)
        @output_buffer = output_buffer
      end

      # Yields a buffer to render to and returns its HTML.
      #
      # A deprecated override of render_in passes its context on to render its
      # children, and expects their HTML in the output buffer of the context.
      # That is a LegacyRenderContext within a tree, or the Arbo context if
      # the override was called directly.
      def self.render(context)
        if context.is_a?(self)
          yield context.output_buffer
          return ActiveSupport::SafeBuffer.new
        end

        html = ActiveSupport::SafeBuffer.new
        yield html
        context.legacy_output_buffer << html if context.is_a?(Context)
        html
      end
    end

    attr_reader :parent
    attr_reader :children, :arbo_context

    def initialize(arbo_context = Arbo::Context.new)
      @arbo_context = arbo_context
      @children = ElementCollection.new
      @parent = nil
    end

    def assigns
      arbo_context.assigns
    end

    def helpers
      arbo_context.helpers
    end

    def tag_name
      @tag_name ||= self.class.name.demodulize.downcase
    end

    def build(*args, &block)
      # Render the block passing ourselves in
      append_return_block(block.call(self)) if block
    end

    def add_child(child)
      return unless child

      if child.is_a?(Array)
        child.each{|item| add_child(item) }
        return @children
      end

      # If its not an element, wrap it in a TextNode
      unless child.is_a?(Element)
        child = Arbo::HTML::TextNode.from_string(child)
      end

      if child.respond_to?(:parent)
        # Remove the child
        child.parent.remove_child(child) if child.parent && child.parent != self
        # Set ourselves as the parent
        child.parent = self
      end

      @children << child
    end

    def remove_child(child)
      child.parent = nil if child.respond_to?(:parent=)
      @children.delete(child)
    end

    def <<(child)
      add_child(child)
    end

    def children?
      @children.any?
    end

    def parent=(parent)
      @parent = parent
    end

    def parent?
      !@parent.nil?
    end

    def ancestors
      if parent?
        [parent] + parent.ancestors
      else
        []
      end
    end

    # TODO: Shouldn't grab whole tree
    def find_first_ancestor(type)
      ancestors.find{|a| a.is_a?(type) }
    end

    def content=(contents)
      clear_children!
      add_child(contents)
    end

    def get_elements_by_tag_name(tag_name)
      elements = ElementCollection.new
      children.each do |child|
        elements << child if child.tag_name == tag_name
        elements.concat(child.get_elements_by_tag_name(tag_name))
      end
      elements
    end
    alias_method :find_by_tag, :get_elements_by_tag_name

    def get_elements_by_class_name(class_name)
      elements = ElementCollection.new
      children.each do |child|
        elements << child if child.class_list.include?(class_name)
        elements.concat(child.get_elements_by_class_name(class_name))
      end
      elements
    end
    alias_method :find_by_class, :get_elements_by_class_name

    def content
      children.to_s
    end

    def html_safe
      to_s
    end

    def indent_level
      parent? ? parent.indent_level + 1 : 0
    end

    def each(&block)
      [to_s].each(&block)
    end

    def inspect
      content
    end

    def to_str
      Arbo.deprecator.warn("don't rely on implicit conversion of Element to String")
      content
    end

    def to_s
      Arbo.deprecator.warn("#render_to should be defined for rendering #{method_owner(:to_s)} instead of #to_s")
      content
    end

    # Renders the element and returns its HTML, leaving the output buffer of
    # the view context alone. This is the interface Action View expects of an
    # object passed to +render+.
    #
    # Subclasses customize rendering by overriding #render_to, not this method.
    def render_in(view_context = nil)
      LegacyRenderContext.render(view_context) { |buffer| render_to(buffer) }
    end

    # Appends the HTML of the element to the buffer.
    def render_to(buffer)
      children.each { |element| element.render_to_or_to_s(buffer) }
    end

    # Appends the element to the buffer with render_to, unless a closer
    # ancestor overrides only the deprecated render_in.
    #
    # @api private
    def render_to_or_render_in(buffer)
      if method_owner(:render_in) == Element || method_distance(:render_to) <= method_distance(:render_in)
        render_to(buffer)
      else
        Arbo.deprecator.warn("#render_to should be defined for rendering #{method_owner(:render_in)} instead of #render_in")
        length = buffer.length
        html = render_in(LegacyRenderContext.new(arbo_context, buffer))
        # An override either appended to the buffer or returned its HTML.
        buffer << html if buffer.length == length && !html.equal?(buffer)
      end
    end

    # As render_to_or_render_in, unless a closer ancestor overrides only to_s.
    #
    # @api private
    def render_to_or_to_s(buffer)
      if [method_distance(:render_to), method_distance(:render_in)].min <= method_distance(:to_s)
        render_to_or_render_in(buffer)
      else
        Arbo.deprecator.warn("#render_to should be defined for rendering #{method_owner(:to_s)} instead of #to_s")
        buffer << to_s
      end
    end

    # Appends the element to the output buffer of the context passed to a
    # deprecated override of render_in, which may render its children with this.
    #
    # @deprecated Override #render_to and use #render_to_or_to_s instead.
    def render_in_or_to_s(context)
      Arbo.deprecator.warn("#render_in_or_to_s is deprecated, override #render_to and use #render_to_or_to_s instead")
      LegacyRenderContext.render(context) { |buffer| render_to_or_to_s(buffer) }
    end

    def +(element)
      case element
      when Element, ElementCollection
      else
        element = Arbo::HTML::TextNode.from_string(element)
      end
      to_ary + element
    end

    def to_ary
      ElementCollection.new [Proxy.new(self)]
    end
    alias_method :to_a, :to_ary

    private

    # Resets the Elements children
    def clear_children!
      @children.clear
    end

    # Implements the method lookup chain. When you call a method that
    # doesn't exist, we:
    #
    #  1. Try to call the method on the current DOM context
    #  2. Return an assigned variable of the same name
    #  3. Call the method on the helper object
    #  4. Call super
    #
    ruby2_keywords def method_missing(name, *args, &block)
      if current_arbo_element.respond_to?(name)
        current_arbo_element.send name, *args, &block
      elsif assigns && assigns.has_key?(name)
        assigns[name]
      elsif helpers.respond_to?(name)
        helper_capture(name, *args, &block)
      else
        super
      end
    end

    # The helper might have a block that builds Arbo elements
    # which will be rendered (#to_s) inside ActionView::Base#capture.
    # We do not want such elements added to self, so we push a dummy
    # current_arbo_element.
    ruby2_keywords def helper_capture(name, *args, &block)
      s = ""
      within(Element.new) { s = helpers.send(name, *args, &block) }
      s.is_a?(Element) ? s.to_s : s
    end

    def method_distance(name)
      self.class.ancestors.index method_owner(name)
    end

    def method_owner(name)
      self.class.instance_method(name).owner
    end
  end
end
