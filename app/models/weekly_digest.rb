# frozen_string_literal: true

class WeeklyDigest
  ID_REGEXP = /\A(\d{4})-w(\d{1,2})\z/i

  attr_reader :beginning, :ending

  def self.current
    new(Time.zone.today)
  end

  def self.find(week_id = nil)
    return current if week_id.blank?

    year, week = week_id.to_s.match(ID_REGEXP)&.captures
    raise ActiveRecord::RecordNotFound if year.blank?

    new(Date.commercial(year.to_i, week.to_i))
  rescue ArgumentError
    raise ActiveRecord::RecordNotFound
  end

  def initialize(date)
    date = date.to_date
    @beginning = date.beginning_of_week
    @ending = date.end_of_week
  end

  def to_param
    format("%<year>04d-w%<week>02d", year: beginning.cwyear, week: beginning.cweek)
  end

  def range
    beginning.beginning_of_day..ending.end_of_day
  end

  # 本周下水的船，按本周收到的助航排序
  def products
    @products ||= Product.with_period_boosts(range)
      .where(launched_at: range)
      .order(Arel.sql("COUNT(boosts.id) DESC, products.launched_at DESC"))
      .preload(:user, :topic).to_a
  end

  def podium
    products.first(3)
  end

  def others
    products.drop(3)
  end

  def boosts_count
    @boosts_count ||= begin
      topic_ids = Product.launched.pluck(:topic_id)
      Action.where(action_type: "like", target_type: "Topic", target_id: topic_ids, created_at: range).count
    end
  end

  def feedback_count
    @feedback_count ||= Reply.without_system
      .where(topic_id: Product.launched.select(:topic_id), created_at: range).count
  end

  def logs_count
    @logs_count ||= Topic.without_ban.ship_logs.where(created_at: range).count
  end

  def previous
    self.class.new(beginning - 7)
  end

  def next
    nxt = self.class.new(beginning + 7)
    nxt.beginning <= Time.zone.today ? nxt : nil
  end

  def current?
    Time.zone.today.between?(beginning, ending)
  end

  def excellent_topics
    @excellent_topics ||= Topic.excellent.without_ban
      .where(created_at: beginning.beginning_of_day..ending.end_of_day)
      .includes(:user, :node)
      .recent
  end

  def title
    I18n.t("weeklies.title", year: beginning.cwyear, week: beginning.cweek)
  end
end
