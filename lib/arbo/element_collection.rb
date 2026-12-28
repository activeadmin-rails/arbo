module Arbo

  # Stores a collection of Element objects
  class ElementCollection < Array

    def +(other)
      self.class.new(super)
    end

    def -(other)
      self.class.new(super)
    end

    def &(other)
      self.class.new(super)
    end

    def to_s
      self.collect do |element|
        element.to_s
      end.join('').html_safe
    end

    # Returns the HTML of the elements.
    def render_in(view_context = nil)
      Element::LegacyRenderContext.render(view_context) { |buffer| render_to(buffer) }
    end

    # Appends the HTML of the elements to the buffer.
    def render_to(buffer)
      each { |element| element.render_to_or_render_in(buffer) }
    end
  end

end
