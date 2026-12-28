require 'spec_helper'

describe Arbo::HTML::Tag do

  let(:tag){ Arbo::HTML::Tag.new }

  describe "building a new tag" do
    before { tag.build "Hello World", id: "my_id" }

    it "should set the contents to a string" do
      expect(tag.content).to eq("Hello World")
    end

    it "should set the hash of options to the attributes" do
      expect(tag.attributes).to eq({ id: "my_id" })
    end
  end

  describe "creating a tag 'for' an object" do
    let(:model_name){ double(singular: "resource_class")}
    let(:resource_class){ double(model_name: model_name) }
    let(:resource){ double(class: resource_class, to_key: ['5'])}

    before do
      tag.build for: resource
    end
    it "should set the id to the type and id" do
      expect(tag.id).to eq("resource_class_5")
    end

    it "should add a class name" do
      expect(tag.class_list).to include("resource_class")
    end


    describe "for an object that doesn't have a model_name" do
      let(:resource_class){ double(name: 'ResourceClass') }

      before do
        tag.build for: resource
      end

      it "should set the id to the type and id" do
        expect(tag.id).to eq("resource_class_5")
      end

      it "should add a class name" do
        expect(tag.class_list).to include("resource_class")
      end
    end

    describe "with a default_id_for_prefix" do

      let(:tag) do
        Class.new(Arbo::HTML::Tag) do
          def default_id_for_prefix
            "a_prefix"
          end
        end.new
      end

      it "should set the id to the type and id" do
        expect(tag.id).to eq("a_prefix_resource_class_5")
      end

    end
  end

  describe "creating a tag with a for attribute" do
    it "sets the `for` attribute when a string is given" do
      tag.build for: "email"
      expect(tag.attributes[:for]).to eq "email"
    end

    it "sets the `for` attribute when a symbol is given" do
      tag.build for: :email
      expect(tag.attributes[:for]).to eq :email
    end
  end

  describe "css class names" do

    it "should add a class" do
      tag.add_class "hello_world"
      expect(tag.class_names).to eq("hello_world")
    end

    it "should remove_class" do
      tag.add_class "hello_world"
      expect(tag.class_names).to eq("hello_world")
      tag.remove_class "hello_world"
      expect(tag.class_names).to eq("")
    end

    it "should not add a class if it already exists" do
      tag.add_class "hello_world"
      tag.add_class "hello_world"
      expect(tag.class_names).to eq("hello_world")
    end

    it "should seperate classes with space" do
      tag.add_class "hello world"
      expect(tag.class_list.size).to eq(2)
    end

    it "should create a class list from a string" do
      tag = Arbo::HTML::Tag.new
      tag.build(class: "first-class")
      tag.add_class "second-class"
      expect(tag.class_list.size).to eq(2)
    end

    it "should create a class list from a symbol" do
      tag.build(class: :first)
      tag.add_class "second"
      expect(tag.class_names).to eq("first second")
    end

  end

  describe "#render_in" do
    before { tag.build "Hello World", id: "my_id" }

    it "renders tag" do
      html = tag.render_in(Arbo::Context.new)

      expect(html).to eq "<tag id=\"my_id\">Hello World</tag>\n"
    end

    it "returns html safe html" do
      expect(tag.render_in(Arbo::Context.new)).to be_html_safe
    end

    it "does not append to the output buffer of the view context" do
      view_context = Struct.new(:output_buffer).new(ActiveSupport::SafeBuffer.new("before"))

      expect(tag.render_in(view_context)).to eq "<tag id=\"my_id\">Hello World</tag>\n"
      expect(view_context.output_buffer).to eq "before"
    end

    it "returns the same html each time" do
      expect(tag.render_in).to eq tag.render_in
    end

    it "returns the html of a nested tag" do
      context = Arbo::Context.new { section { div { span "Hello" } } }
      nested = context.children.first.children.first

      expect(nested.render_in).to eq "  <div>\n    <span>Hello</span>\n  </div>\n"
    end
  end

  describe "#render_to" do
    it "appends the tag to the buffer" do
      tag.build "Hello World", id: "my_id"
      buffer = ActiveSupport::SafeBuffer.new("before")

      tag.render_to(buffer)

      expect(buffer).to eq "before<tag id=\"my_id\">Hello World</tag>\n"
    end

    it "is used to render a subclass nested in a tree" do
      custom = Class.new(Arbo::HTML::Span) do
        def render_to(buffer) = buffer << "<custom/>\n".html_safe
      end
      context = Arbo::Context.new { section { insert_tag(custom) } }

      expect(Arbo.deprecator).not_to receive(:warn)
      expect(context.render_in).to eq "<section>\n<custom/>\n</section>\n"
    end
  end

  describe "a nested subclass that overrides render_in instead of render_to" do
    def render(legacy)
      Arbo::Context.new { section { insert_tag(legacy) { b "Hello" } } }.render_in
    end

    before { allow(Arbo.deprecator).to receive(:warn) }

    it "warns that render_to should be defined" do
      legacy = Class.new(Arbo::HTML::Span) do
        def tag_name = "span"
        def render_in(context) = super
      end

      render(legacy)

      expect(Arbo.deprecator).to have_received(:warn).with(/#render_to should be defined .* instead of #render_in/)
    end

    it "renders an override that appends to the output buffer around super" do
      legacy = Class.new(Arbo::HTML::Span) do
        def tag_name = "span"

        def render_in(context)
          context.output_buffer << "<!-- before -->\n".html_safe
          super
          context.output_buffer << "<!-- after -->\n".html_safe
        end
      end

      expect(render(legacy)).to eq <<~HTML
        <section>
        <!-- before -->
          <span>
            <b>Hello</b>
          </span>
        <!-- after -->
        </section>
      HTML
    end

    it "renders an override that appends its html and returns it" do
      legacy = Class.new(Arbo::HTML::Span) do
        def render_in(context) = "<custom/>\n".html_safe.tap { |html| context.output_buffer << html }
      end

      expect(render(legacy)).to eq "<section>\n<custom/>\n</section>\n"
    end

    it "renders an override that only returns its html" do
      legacy = Class.new(Arbo::HTML::Span) do
        def render_in(context) = "<custom/>\n".html_safe
      end

      expect(render(legacy)).to eq "<section>\n<custom/>\n</section>\n"
    end

    it "gives the override the helpers of the Arbo context" do
      legacy = Class.new(Arbo::HTML::Span) do
        def render_in(context) = context.output_buffer << context.helpers.greeting
      end
      helpers = Struct.new(:greeting).new("Hi")

      html = Arbo::Context.new({}, helpers) { section { insert_tag(legacy) } }.render_in

      expect(html).to eq "<section>\nHi</section>\n"
    end
  end

  describe "a nested subclass that renders its children with render_in_or_to_s" do
    legacy = Class.new(Arbo::HTML::Span) do
      def render_in(context)
        children.each { |element| element.render_in_or_to_s(context) }
        context.output_buffer << "<!-- after -->\n".html_safe
      end
    end

    before { allow(Arbo.deprecator).to receive(:warn) }

    it "renders each child once, in place" do
      context = Arbo::Context.new { section { insert_tag(legacy) { b "Hello"; i "World" } } }

      expect(context.render_in.gsub(/^ +/, "")).to eq <<~HTML
        <section>
        <b>Hello</b>
        <i>World</i>
        <!-- after -->
        </section>
      HTML
    end

    it "renders a child that overrides only to_s" do
      child = Class.new(Arbo::HTML::Span) { def to_s = "<custom/>\n".html_safe }
      context = Arbo::Context.new { insert_tag(legacy) { insert_tag(child) } }

      expect(context.render_in).to eq "<custom/>\n<!-- after -->\n"
    end

    it "warns that render_to_or_to_s should be used" do
      Arbo::Context.new { insert_tag(legacy) { b "Hello" } }.render_in

      expect(Arbo.deprecator).to have_received(:warn).with(/#render_in_or_to_s is deprecated/)
    end
  end

  describe "a subclass that renders its children from an override of render_in" do
    {
      "render_in on each child" => ->(element, context) { element.children.each { |child| child.render_in(context) } },
      "render_in on the collection" => ->(element, context) { element.children.render_in(context) },
      "render_in_or_to_s on each child" => ->(element, context) { element.children.each { |child| child.render_in_or_to_s(context) } }
    }.each do |description, render_children|
      context "with #{description}" do
        legacy = Class.new(Arbo::HTML::Span) do
          define_method(:render_in) do |context = arbo_context|
            pos = context.output_buffer.length
            context.output_buffer << "<custom>\n".html_safe
            render_children.call(self, context)
            context.output_buffer << "</custom>\n".html_safe
            context.output_buffer.to_str[pos..].html_safe
          end
        end

        let(:helpers) { Struct.new(:output_buffer).new(ActiveSupport::SafeBuffer.new("before")) }
        let(:arbo) { Arbo::Context.new({}, helpers) { insert_tag(legacy) { b "Hello"; insert_tag(legacy) { i "World" } } } }
        let(:html) { "<custom>\n<b>Hello</b>\n<custom>\n<i>World</i>\n</custom>\n</custom>\n" }

        before { allow(Arbo.deprecator).to receive(:warn) }

        it "renders them once within a tree" do
          expect(arbo.render_in.gsub(/^ +/, "")).to eq html
        end

        it "renders them once each time it is called directly" do
          element = arbo.children.first

          2.times { expect(element.render_in.gsub(/^ +/, "")).to eq html }
          expect(helpers.output_buffer).to eq "before"
        end
      end
    end
  end

  describe "a nested subclass that overrides only to_s" do
    it "is rendered with to_s, with a warning" do
      legacy = Class.new(Arbo::HTML::Span) { def to_s = "<custom/>\n".html_safe }
      context = Arbo::Context.new { insert_tag(legacy) }

      expect(Arbo.deprecator).to receive(:warn).with(/#render_to should be defined .* instead of #to_s/)
      expect(context.render_in).to eq "<custom/>\n"
    end
  end
end
