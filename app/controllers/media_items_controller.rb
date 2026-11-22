class MediaItemsController < ApplicationController
  def index
    @media_item  = MediaItem.new(format: "mp4")
    @media_items = MediaItem.order(created_at: :desc)
  end

  def create
    @media_item = MediaItem.new(media_item_params)

    if @media_item.save
      redirect_to root_path, status: :see_other
    else
      @media_items = MediaItem.order(created_at: :desc)
      render :index, status: :unprocessable_entity
    end
  end

  def destroy
    MediaItem.find(params[:id]).destroy
    redirect_to root_path, status: :see_other
  end

  private

  def media_item_params
    params.expect(media_item: [ :url, :format ])
  end
end
