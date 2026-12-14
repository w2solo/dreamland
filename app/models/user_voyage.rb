# frozen_string_literal: true

# 船长主页的“航程”格子：过去一年每天发帖、回帖和写航行日志的次数
class UserVoyage
  WEEKS = 52

  Day = Struct.new(:date, :posts, :logs) do
    def level
      return 0 if posts.zero?
      return 1 if posts == 1
      return 2 if posts <= 3
      3
    end

    def log?
      logs.positive?
    end
  end

  attr_reader :user

  def initialize(user)
    @user = user
  end

  def start_date
    @start_date ||= (Time.zone.today - (WEEKS * 7 - 1)).beginning_of_week
  end

  def days
    @days ||= begin
      topics = counts_by_day(user.topics.where(log_product_id: nil))
      replies = counts_by_day(user.replies.without_system)
      logs = counts_by_day(user.topics.ship_logs)
      (start_date..Time.zone.today).map do |date|
        Day.new(date, topics[date].to_i + replies[date].to_i, logs[date].to_i)
      end
    end
  end

  # 按周分列，网格从上到下是周一到周日
  def weeks
    days.each_slice(7).to_a
  end

  def total_logs
    days.sum(&:logs)
  end

  def active_days
    days.count { |d| d.posts.positive? || d.log? }
  end

  private

  def counts_by_day(scope)
    tz = ActiveRecord::Base.connection.quote(Time.zone.tzinfo.name)
    day = Arel.sql("DATE(#{scope.table_name}.created_at AT TIME ZONE 'UTC' AT TIME ZONE #{tz})")
    scope.unscope(:order).where("#{scope.table_name}.created_at >= ?", start_date.beginning_of_day)
      .group(day).count
      .transform_keys { |k| k.is_a?(Date) ? k : Date.parse(k.to_s) }
  end
end
