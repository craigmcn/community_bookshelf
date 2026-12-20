Rails.application.routes.draw do
  mount Handbook::Engine => "/help"
end
