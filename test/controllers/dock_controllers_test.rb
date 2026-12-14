# frozen_string_literal: true

require "spec_helper"

describe HomeController do
  let(:user) { create :user }

  setup do
    Setting.stubs(:ban_words_in_body).returns([])
  end

  it "filters dock activity by tab" do
    product = create(:product, user: user)
    log = create(:topic, user: user, log_product: product, title: "Ship log entry")
    ask = create(:topic, title: "Need feedback here", feedback_wanted: true)
    chat = create(:topic, title: "Plain chat")

    get root_path, params: {tab: "logs"}
    assert_includes response.body, log.title
    refute_includes response.body, chat.title

    get root_path, params: {tab: "feedback"}
    assert_includes response.body, ask.title
    refute_includes response.body, log.title

    get root_path, params: {tab: "discuss"}
    assert_includes response.body, chat.title
    refute_includes response.body, log.title
  end

  it "shows my ships when signed in" do
    create(:product, user: user, name: "Mine Ship")
    sign_in user
    get root_path
    assert_equal 200, response.status
    assert_select ".my-ships", text: /Mine Ship/
  end
end

describe ProductsController do
  let(:user) { create :user }

  setup do
    Setting.stubs(:ban_words_in_body).returns([])
  end

  it "filters by status and keeps the ranking" do
    create(:product, name: "Built Ship", status: :building)
    create(:product, name: "Shipped Ship", status: :shipped)

    get products_path, params: {status: "building"}
    assert_equal 200, response.status
    assert_includes response.body, "Built Ship"
    refute_includes response.body, "Shipped Ship"
  end

  it "sorts by newest" do
    create(:product, name: "Older Ship", launched_at: 3.days.ago)
    create(:product, name: "Newer Ship", launched_at: 1.hour.ago)
    get products_path, params: {sort: "newest"}
    assert response.body.index("Newer Ship") < response.body.index("Older Ship")
  end

  it "follows and unfollows a product" do
    product = create(:product)
    sign_in user

    post follow_product_path(product)
    assert_equal "1", response.body
    delete unfollow_product_path(product)
    assert_equal "0", response.body
  end

  it "requires login to follow" do
    post follow_product_path(create(:product))
    refute_equal 200, response.status
  end
end

describe ShipLogsController do
  let(:user) { create :user }

  setup do
    Setting.stubs(:ban_words_in_body).returns([])
  end

  it "sends makers without a product to the launch form" do
    sign_in user
    get new_ship_log_path
    assert_redirected_to new_product_path
  end

  it "creates a log under the maker's product" do
    product = create(:product, user: user)
    sign_in user
    get new_ship_log_path
    assert_equal 200, response.status

    post ship_logs_path, params: {topic: {log_product_id: product.id, title: "v1.1 released", body: "details"}}
    log = Topic.find_by(title: "v1.1 released")
    assert_redirected_to topic_path(log)
    assert_equal product.id, log.log_product_id
    assert_equal Node::SHIP_LOG_NODE_NAME, log.node.name
  end

  it "rejects logs on someone else's product" do
    other = create(:product)
    sign_in user
    post ship_logs_path, params: {topic: {log_product_id: other.id, title: "sneaky", body: "x"}}
    assert_nil Topic.find_by(title: "sneaky")
  end
end

describe TopicsController do
  let(:user) { create :user }

  setup do
    Setting.stubs(:ban_words_in_body).returns([])
  end

  it "renders product topics with the ship hero, logs tab and boost button" do
    product = create(:product, name: "Hero Ship")
    create(:topic, user: product.user, log_product: product, title: "First log")
    get topic_path(product.topic)
    assert_equal 200, response.status
    assert_select ".ship-hero-name", text: "Hero Ship"
    assert_select "#ship-logs .timeline-title", text: "First log"
    assert_select ".boost-button"
  end

  it "links a ship log back to its product" do
    product = create(:product, name: "Parent Ship")
    log = create(:topic, user: product.user, log_product: product)
    get topic_path(log)
    assert_select ".ship-log-banner", text: /Parent Ship/
  end

  it "expands products mentioned in the body" do
    product = create(:product, name: "Mentioned Ship")
    topic = create(:topic, body: "see /topics/#{product.topic_id}")
    get topic_path(topic)
    assert_select ".mentioned-product", text: /Mentioned Ship/
  end
end

describe WeekliesController do
  setup do
    Setting.stubs(:ban_words_in_body).returns([])
  end

  it "falls back to last week when nothing launched this week yet" do
    create(:product, name: "Last Week Ship", launched_at: 1.week.ago)
    get weekly_path
    assert_equal 200, response.status
    assert_includes response.body, "Last Week Ship"
  end
end

describe Notifications::NotificationsController do
  let(:user) { create :user }

  it "filters notifications by category" do
    Setting.stubs(:ban_words_in_body).returns([])
    product = create(:product, user: user)
    create(:user).like(product.topic)
    Notification.create!(user: user, actor: create(:user), notify_type: "follow")
    sign_in user

    get "/notifications", params: {category: "ships"}
    assert_equal 200, response.status
    assert_select ".notification-product_boost"
    assert_select ".notification-follow", count: 0
  end
end
