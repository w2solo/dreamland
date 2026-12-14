# frozen_string_literal: true

class TopicComponent < ApplicationComponent
  attr_reader :topic, :type, :captains

  delegate :topic_excellent_tag, :topic_close_tag, :timeago, :captain_badge, to: :helpers

  with_collection_parameter :topic

  # captains: user_id => 船长最热的船，用于在作者名后显示“船长 · 船名”
  def initialize(topic:, type: "normal", captains: nil)
    @topic = topic
    @type = type
    @captains = captains
  end

  def render?
    !!@topic
  end

  def flagship
    captains && captains[topic.user_id]
  end

  def log_product
    topic.log_product if topic.log_product_id
  end
end
