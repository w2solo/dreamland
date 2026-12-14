# frozen_string_literal: true

# 船坞（方案 A）相关的小部件
module DockHelper
  STATUS_CLASSES = {"building" => "wip", "shipped" => "ok", "sunset" => "end"}.freeze

  def product_status_tag(product)
    return "" if product.blank?
    content_tag(:span, class: "ship-status ship-status-#{STATUS_CLASSES[product.status]}") do
      t("activerecord.enums.product.status.#{product.status}")
    end
  end

  # 助航：复用作品帖的点赞
  def boost_tag(product, opts = {})
    return "" if product&.topic.blank?
    css = ["boost-button", opts[:class]].compact.join(" ")
    likeable_tag(product.topic, label: t("dock.boost"), icon: "caret-up", class: css)
  end

  def product_follow_tag(product, following: nil)
    return "" if product.blank?
    following = current_user&.follow_product?(product) if following.nil?
    label = following ? t("dock.following_ship") : t("dock.follow_ship")
    link_to "#{label} · #{product.followers_count}", "#",
      class: "btn btn-default btn-follow-product#{" active" if following}",
      data: {id: product.id, count: product.followers_count, following: following ? 1 : 0,
             label_follow: t("dock.follow_ship"), label_following: t("dock.following_ship")}
  end

  # 帖子列表里作者名后的“船长 · 船名”
  def captain_badge(user_id, captains = @captains)
    product = captains && captains[user_id]
    return "" if product.blank?
    link_to t("dock.captain_of", name: product.name), main_app.topic_path(product.topic_id),
      class: "captain-badge", title: product.name
  end

  def ship_cover_tag(product, css: "ship-cover")
    if product.cover.present?
      content_tag(:span, "", class: "#{css} has-image", style: "background-image: url(#{product.cover.url(:large)})")
    else
      content_tag(:span, product.name_initial, class: "#{css} is-fallback")
    end
  end

  def dock_tab_path(tab)
    tab == "all" ? main_app.root_path : main_app.root_path(tab: tab)
  end
end
