let cart = JSON.parse(localStorage.getItem("cart") || "[]");

// Makes text safe to show on the page (stops stray < > & " characters breaking the layout)
function esc(text) {
  return String(text ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

async function loadProducts() {
  const res = await fetch("products.json");
  const data = await res.json();
  const products = data.products.map((p, i) => ({ ...p, id: i + 1 }));
  const grid = document.getElementById("product-grid");

  grid.innerHTML = products.map(p => `
    <div class="card">
      ${p.soldOut ? '<span class="badge">Sold out</span>' : ''}
      <img src="${esc(p.image)}" alt="${esc(p.name)}">
      <h3>${esc(p.name)}</h3>
      ${p.description ? `<p class="desc">${esc(p.description)}</p>` : ""}
      <p class="price">£${Number(p.price).toFixed(2)}</p>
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
