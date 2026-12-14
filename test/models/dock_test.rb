# frozen_string_literal: true

require "test_helper"

# 方案 A · 船坞：助航、航行日志、关注船、合并通知
class DockTest < ActiveSupport::TestCase
  setup do
    Setting.stubs(:ban_words_in_body).returns([])
  end

  def boost!(product, by:)
    by.like(product.topic)
  end

  test "boost_ranking orders this week's boosts and skips products without boosts" do
    hot, warm, cold = 3.times.map { create(:product) }
    2.times { boost!(hot, by: create(:user)) }
    boost!(warm, by: create(:user))

    ranking = Product.boost_ranking(Product.current_week_range).to_a
    assert_equal [hot.id, warm.id], ranking.map(&:id)
    assert_equal [2, 1], ranking.map(&:period_boosts)
    refute_includes ranking.map(&:id), cold.id
  end

  test "boost_ranking ignores boosts outside the range" do
    product = create(:product)
    boost!(product, by: create(:user))
    Action.where(target_id: product.topic_id).update_all(created_at: 3.weeks.ago)

    assert_empty Product.boost_ranking(Product.current_week_range).to_a
  end

  test "ship log must belong to the author's own product" do
    product = create(:product)
    log = build(:topic, user: product.user, log_product: product)
    assert log.valid?

    stranger_log = build(:topic, log_product: product)
    refute stranger_log.valid?
    assert stranger_log.errors[:log_product_id].any?
  end

  test "latest_logs_for returns the newest log per product" do
    product = create(:product)
    create(:topic, user: product.user, log_product: product, title: "old log", created_at: 2.days.ago)
    newest = create(:topic, user: product.user, log_product: product, title: "new log")

    assert_equal newest.id, Product.latest_logs_for([product])[product.id].id
  end

  test "flagships_for picks each maker's most boosted product" do
    user = create(:user)
    small = create(:product, user: user)
    big = create(:product, user: user)
    boost!(big, by: create(:user))

    assert_equal big.id, Product.flagships_for([user.id])[user.id].id
    refute_equal small.id, Product.flagships_for([user.id])[user.id].id
  end

  test "following a product updates the counter" do
    product = create(:product)
    fan = create(:user)
    fan.follow_product(product)
    assert_equal 1, product.reload.followers_count
    assert fan.follow_product?(product)

    fan.unfollow_product(product)
    assert_equal 0, product.reload.followers_count
  end

  test "boosts on the same day merge into one notification" do
    product = create(:product)
    first, second = create(:user), create(:user)

    boost!(product, by: first)
    boost!(product, by: second)

    notes = Notification.where(user_id: product.user_id, notify_type: "product_boost")
    assert_equal 1, notes.count
    assert_equal second.id, notes.first.actor_id
    assert_equal 2, notes.first.boost_count
  end

  test "liking a normal topic does not create a boost notification" do
    topic = create(:topic)
    create(:user).like(topic)
    assert_equal 0, Notification.where(notify_type: "product_boost").count
  end

  test "a new ship log notifies the product's followers once" do
    product = create(:product)
    fan = create(:user)
    fan.follow_product(product)
    fan.follow_user(product.user) # 也关注了船长，不应再收到普通的“发帖”通知

    log = create(:topic, user: product.user, log_product: product)
    NotifyTopicJob.perform_now(log.id)

    notes = Notification.where(user_id: fan.id, target_type: "Topic", target_id: log.id)
    assert_equal ["product_log"], notes.pluck(:notify_type)
    assert_equal product.id, notes.first.second_target_id
  end

  test "publishing with feedback_wanted marks the launch topic" do
    user = create(:user)
    cover = Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/cover.png"), "image/png")
    product = user.products.new(name: "Feedback Ship", tagline: "t", url: "https://example.com/fb", cover: cover)
    product.body = "story"
    product.feedback_wanted = "1"
    Node.stubs(:find_builtin_node).returns(create(:node))

    assert product.publish
    assert product.topic.feedback_wanted?
  end

  test "user voyage counts posts and ship logs per day" do
    product = create(:product)
    create(:topic, user: product.user, log_product: product)
    voyage = UserVoyage.new(product.user)

    today = voyage.days.last
    assert_equal Time.zone.today, today.date
    assert today.log?
    assert_equal 1, voyage.total_logs
    assert_equal 7, voyage.weeks.first.size
  end
end
