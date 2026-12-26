require 'rails/rails_spec_helper'

describe "Building forms" do

  let(:assigns){ {} }
  let(:helpers){ mock_action_view }
  let(:html) { form.to_s }
  let(:output_buffer) { form.render_in(form) }

  describe "building a simple form for" do

    let(:form) do
      arbo do
        form_for MockPerson.new, url: "/" do |f|
          f.label :name
          f.text_field :name
        end
      end
    end

    it "should build a form" do
      expect(html).to have_selector("form")
    end

    it "should include the hidden authenticity token" do
      expect(html).to have_selector('input[type="hidden"][name="authenticity_token"][value="AUTH_TOKEN"]', visible: :hidden)
    end

    it "should create a label" do
      expect(html).to have_selector("form label[for=mock_person_name]")
    end

    it "should create a text field" do
      expect(html).to have_selector("form input[type=text]")
    end

    it "should render equally with each strategy" do
      expect(output_buffer).to eq html
    end
  end

  describe "building a form with blocks and keyword arguments" do

    let(:form) do
      arbo do
        form_for MockPerson.new, url: "/" do |f|
          f.label(:name) { "Your name" }
          f.select(:name) { "<option>Ann</option>".html_safe }
          f.fields(:address, model: MockPerson.new) { |address| address.text_field(:name) }
        end
      end
    end

    it "passes the block to label" do
      expect(html).to have_css("label[for=mock_person_name]", text: "Your name")
    end

    it "passes the block to select" do
      expect(html).to have_css("select > option", text: "Ann")
    end

    it "passes the keyword arguments" do
      expect(html).to have_field("mock_person[address][name]")
    end

  end

  describe "building a form with fields for" do

    let(:form) do
      arbo do
        form_for MockPerson.new, url: "/" do |f|
          f.label :name
          f.text_field :name
          f.fields_for :permission do |pf|
            pf.label :admin
            pf.check_box :admin
          end
        end
      end
    end

    it "should render nested label" do
      expect(html).to have_selector("form label[for=mock_person_permission_admin]", text: "Admin")
    end

    it "should render nested label" do
      expect(html).to have_selector("form input[type=checkbox][name='mock_person[permission][admin]']")
    end

    it "should not render a div for the proxy" do
      expect(html).not_to have_selector("form div.fields_for_proxy")
    end

    it "should render equally with each strategy" do
      expect(output_buffer).to eq html
    end

  end

  describe "forms with other elements" do
    let(:form) do
      arbo do
        form_for MockPerson.new, url: "/" do |f|

          div do
            f.label :name
            f.text_field :name
          end

          para do
            f.label :name
            f.text_field :name
          end

          div class: "permissions" do
            f.fields_for :permission do |pf|
              div class: "permissions_label" do
                pf.label :admin
              end
              pf.check_box :admin
            end
          end

        end
      end
    end

    it "should correctly nest elements" do
      expect(html).to have_selector("form > p > label")
    end

    it "should correnctly nest elements within fields for" do
      expect(html).to have_selector("form > div.permissions > div.permissions_label label")
    end

    it "should render equally with each strategy" do
      expect(output_buffer).to eq html
    end
  end


end
