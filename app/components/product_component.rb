# frozen_string_literal: true

class ProductComponent < ApplicationComponent
  attr_reader :product, :variant, :show_status, :latest_logs

  delegate :timeago, :boost_tag, :product_status_tag, :ship_cover_tag, to: :helpers

  with_collection_parameter :product

  # variant: card（默认）| compact（侧栏一行）
  # latest_logs: product_id => 最近一篇航行日志，传了就在卡片上显示
  def initialize(product:, variant: "card", show_status: false, latest_logs: nil)
    @product = product
    @variant = variant
    @show_status = show_status
    @latest_logs = latest_logs
  end

  def render?
    @product.present? && @product.topic.present?
  end

  def compact?
    variant.to_s == "compact"
  end

  def topic
    product.topic
  end

  def latest_log
    latest_logs && latest_logs[product.id]
  end

  def replies_count
    topic&.replies_count.to_i
  end
end
