let cart = JSON.parse(localStorage.getItem("cart") || "[]");

async function loadProducts() {
  const res = await fetch("products.json");
  const products = await res.json();
  const grid = document.getElementById("product-grid");

  grid.innerHTML = products.map(p => `
    <div class="card">
      ${p.soldOut ? '<span class="badge">Sold out</span>' : ''}
      <img src="${p.image}" alt="${p.name}">
      <h3>${p.name}</h3>
      <p>£${p.price.toFixed(2)}</p>
      <button ${p.soldOut ? "disabled" : ""} onclick="addToCart(${p.id})">
        ${p.soldOut ? "Sold out" : "Add to cart"}
      </button>
    </div>
  `).join("");

  window.allProducts = products;
  updateCount();
}

function addToCart(id) {
  cart.push(id);
  localStorage.setItem("cart", JSON.stringify(cart));
  updateCount();
}

function updateCount() {
  document.getElementById("cart-count").textContent = cart.length;
}

loadProducts();