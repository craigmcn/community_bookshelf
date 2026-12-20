Handbook::Engine.routes.draw do
  # Editor routes (H2). Reading pages (pages#show), search, contexts and votes come in H3 onwards.
  resources :sections, except: [:show] do
    patch :move, on: :member
    resources :pages, only: [:new, :create]
  end
  resources :pages, only: [:edit, :update, :destroy] do
    patch :move, on: :member
    resources :entries, only: [:new, :create]
  end
  resources :entries, only: [:edit, :update, :destroy] do
    patch :move, on: :member
  end
end
