class AddImageToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :image_data, :binary
    add_column :posts, :image_content_type, :string
  end
end
