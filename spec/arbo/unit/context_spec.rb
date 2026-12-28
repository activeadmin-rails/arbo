# coding: utf-8
require 'spec_helper'

describe Arbo::Context do

  let(:context) do
    Arbo::Context.new do
      h1 "札幌市北区" # Add some HTML to the context
    end
  end

  it "should not increment the indent_level" do
    expect(context.indent_level).to eq(-1)
  end

  it "should return a bytesize" do
    expect(context.bytesize).to eq(25)
  end

  it "should return a length" do
    expect(context.length).to eq(25)
  end

  it "should delegate missing methods to the html string" do
    expect(context).to respond_to(:index)
    expect(context.index('<')).to eq(0)
  end

  it "should use a cached version of the HTML for method delegation" do
    expect(context).to receive(:render_in).once.and_return("<h1>札幌市北区</h1>")
    expect(context.index('<')).to eq(0)
    expect(context.index('<')).to eq(0)
  end

  it "keeps the current element when setting it to nil fails" do
    expect {
      context.with_current_arbo_element(nil) {}
    }.to raise_error(ArgumentError, /Can't be in the context of nil/)
    expect(context.current_arbo_element).to be(context)
    expect(context.h2("Still building").parent).to be(context)
  end

  context "when an error is raised in a nested block" do
    let(:context) do
      described_class.new do
        ul do
          li do
            'item one'
          end
          li do
            raise 'error talking to the db'
          end
        end
      rescue StandardError
        para 'Uh oh! DB call failed'
      end
    end

    it "properly resets the element buffer" do
      expect(context.current_arbo_element).to be_a(described_class)
    end
  end
end
