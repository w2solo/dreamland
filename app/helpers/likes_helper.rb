# frozen_string_literal: true

module LikesHelper
  # Likeable Helper
  #
  # params
  # - likeable - Like target
  # - :cache - when true, will not check current user is liked, directly return no like status for cache.
  # - :class - Add class for link, for example: "btn btn-default"
  def likeable_tag(likeable, opts = {})
    return "" if likeable.blank?

    # :label 传入时按“助航 12”这种格式显示（前端用 data-label 保持一致）
    label = if opts[:label]
      [opts[:label], likeable.likes_count].join(" ")
    else
      likeable.likes_count == 0 ? "" : "#{likeable.likes_count} #{t("common.likes")}"
    end

    liked = false

    if opts[:cache].blank? && current_user
      target_type = likeable.class.name
      defined_action = User.find_defined_action(:like, target_type)
      return "" unless defined_action

      liked = current_user.send("like_#{defined_action[:action_name]}_ids").include?(likeable.id)
    end

    title = t("common.unlike")

    state = if opts[:cache].blank? && liked
      "active"
    else
      "deactive"
    end

    icon_label = icon_tag(opts[:icon] || "heart", label: label)
    css_classes = ["likeable", state]
    css_classes << opts[:class] if opts[:class]

    data = {
      count: likeable.likes_count,
      state: state,
      type: likeable.class.name,
      id: likeable.id
    }
    data[:label] = opts[:label] if opts[:label]

    link_to(icon_label, "#", title: title, data: data, class: css_classes.join(" "))
  end
end
