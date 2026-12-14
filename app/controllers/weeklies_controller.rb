# frozen_string_literal: true

class WeekliesController < ApplicationController
  def show
    @digest = WeeklyDigest.find(params[:id])
    # /weekly 默认看本周；本周还没有船下水（比如周一一早）就先展示上一期
    @digest = @digest.previous if params[:id].blank? && @digest.products.empty?
    @page_title = @digest.title
    @current = ["/weekly"]

    respond_to do |format|
      format.html
      format.rss { render layout: false }
    end
  end
end
