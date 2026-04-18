document.addEventListener("DOMContentLoaded", function() {
    const mainContainer = document.getElementById("main-container");
    const playerNameSpan = document.getElementById("player-name");
    const closeBtn = document.getElementById("close-btn");
    const searchInput = document.getElementById("search-input");

    const racingTabBtn = document.getElementById("racing-tab-btn");
    const accountTabBtn = document.getElementById("account-tab-btn");
    const racingContent = document.getElementById("racing-content");
    const accountContent = document.getElementById("account-content");
    const newRaceBtn = document.getElementById("new-race-btn");
    const createBtnText = document.getElementById("create-btn-text");
    const raceCountSpan = document.getElementById("race-count");
    const lobbyGrid = document.getElementById("lobby-grid");
    const noRacesMsg = document.getElementById("no-races-msg");

    const accountNameInput = document.getElementById("account-name-input");
    const saveAccountBtn = document.getElementById("save-account-btn");

    const createRaceModal = document.getElementById("create-race-modal");
    const closeCreateModal = document.getElementById("close-create-modal");
    const lobbyNameInput = document.getElementById("lobby-name-input");
    const lapsInput = document.getElementById("laps-input");
    const maxPlayersInput = document.getElementById("max-players-input");
    const confirmCreateBtn = document.getElementById("confirm-create-btn");

    const invitePlayerModal = document.getElementById("invite-player-modal");
    const closeInviteModal = document.getElementById("close-invite-modal");
    const inviteIdInput = document.getElementById("invite-id-input");
    const confirmInviteBtn = document.getElementById("confirm-invite-btn");

    const scoreboardContainer = document.getElementById("scoreboard-container");
    const sbCurrentLap = document.getElementById("sb-current-lap");
    const sbTotalLaps = document.getElementById("sb-total-laps");
    const sbTop5Grid = document.getElementById("sb-top5-grid");
    const sbCurrentPlayerGrid = document.getElementById("sb-current-player");

    let currentLobbyIdForInvite = null;
    let localPlayerId = null;

    // Set config values dynamically for inputs
    fetch(`https://${GetParentResourceName()}/getConfig`, { method: 'POST', body: JSON.stringify({}) }).then(resp => resp.json()).then(resp => {
        if (resp && resp.Config) {
            maxPlayersInput.value = resp.Config.MaxLobbyPlayers;
            maxPlayersInput.max = resp.Config.MaxLobbyPlayers;
        }
    });

    // Receive message from Lua
    window.addEventListener("message", function(event) {
        let item = event.data;
        if (item.type === "toggle") {
            if (item.display) {
                playerNameSpan.textContent = item.playerName;
                accountNameInput.value = item.playerName;
                localPlayerId = item.sourceId; // Assumes sourceId passed from Lua
                updateRaceLobbies(item.raceInfo);
                mainContainer.style.display = "flex";
            } else {
                mainContainer.style.display = "none";
            }
        }
        
        if (item.type === "updateRaceInfo") {
            updateRaceLobbies(item.raceInfo);
        }

        if (item.type === "updateAccountInfo") {
             // Handle account name saving logic if successful on server
        }

        if (item.type === "updateScoreboard") {
            updateRaceScoreboard(item.scoreboard);
        }
        
        if (item.type === "updateRaceStats") {
            sbCurrentLap.textContent = item.currentLap;
            sbTotalLaps.textContent = item.totalLaps;
        }
        
        if (item.type === "hideScoreboard") {
            scoreboardContainer.style.display = "none";
        }
    });

    // Close on escape key
    document.onkeyup = function(data) {
        if (data.which === 27 && mainContainer.style.display === "flex") {
            fetch(`https://${GetParentResourceName()}/closeUI`, { method: 'POST', body: JSON.stringify({}) });
            mainContainer.style.display = "none";
        }
    };

    closeBtn.onclick = function() {
        fetch(`https://${GetParentResourceName()}/closeUI`, { method: 'POST', body: JSON.stringify({}) });
        mainContainer.style.display = "none";
    };

    // Tab Switching
    racingTabBtn.onclick = function() {
        racingTabBtn.classList.add("active");
        accountTabBtn.classList.remove("active");
        racingContent.style.display = "block";
        accountContent.style.display = "none";
    };

    accountTabBtn.onclick = function() {
        accountTabBtn.classList.add("active");
        racingTabBtn.classList.remove("active");
        accountContent.style.display = "block";
        racingContent.style.display = "none";
    };

    // Race Lobby Logic
    newRaceBtn.onclick = function() {
        if (createBtnText.textContent === "CREATE NEW RACE") {
            createRaceModal.style.display = "flex";
        }
    };

    closeCreateModal.onclick = function() {
        createRaceModal.style.display = "none";
    };

    confirmCreateBtn.onclick = function() {
        fetch(`https://${GetParentResourceName()}/createRace`, {
            method: 'POST',
            body: JSON.stringify({
                lobbyName: lobbyNameInput.value,
                totalLaps: parseInt(lapsInput.value),
                maxPlayers: parseInt(maxPlayersInput.value)
            })
        });
        createRaceModal.style.display = "none";
        // Reset inputs
        lobbyNameInput.value = "";
        lapsInput.value = "3";
        maxPlayersInput.value = maxPlayersInput.max;
    };

    // Account Logic
    saveAccountBtn.onclick = function() {
        fetch(`https://${GetParentResourceName()}/updateAccountName`, {
            method: 'POST',
            body: JSON.stringify({
                name: accountNameInput.value
            })
        });
    };

    // Lobby Grid Updates
    function updateRaceLobbies(raceInfo) {
        if (!raceInfo || !raceInfo.activeRaces) return; // Stop if no data
        
        lobbyGrid.innerHTML = '';
        
        // Add this safety check!
        const allPlayersList = raceInfo.allPlayers || []; 

        let count = 0;
        let sortedRaces = Object.values(raceInfo.activeRaces);

        sortedRaces.forEach(race => {
            count++;
            const card = document.createElement("div");
            card.className = "card";

            let leaderName = "Unknown";
            // Use the safety list here
            allPlayersList.forEach(p => { 
                if (p.source == race.leaderId) leaderName = p.playerName; 
        });

        sortedRaces.forEach(race => {
            count++;
            
            // Create Card
            const card = document.createElement("div");
            card.classList.add("card");
            if (race.status === "started") card.classList.add("race-active");

            let leaderName = "Unknown";
            raceInfo.allPlayers.forEach(p => { if (p.source == race.leaderId) leaderName = p.playerName; });

            card.innerHTML = `
                <div class="card-title">${race.lobbyName}</div>
                <div class="card-detail">
                    <span class="card-icon"><i class="fas fa-crown"></i></span>
                    <span class="name">Leader: ${leaderName}</span>
                </div>
                <div class="card-detail">
                    <span class="card-icon"><i class="fas fa-users"></i></span>
                    <span class="players">${race.players.length}/${race.maxPlayers} Players</span>
                </div>
                <div class="card-detail">
                    <span class="card-icon"><i class="fas fa-flag-checkered"></i></span>
                    <span class="laps">${race.totalLaps} Laps</span>
                </div>
                <div class="card-actions">
                    </div>
            `;
            
            // Leader Actions
            if (localPlayerId == race.leaderId) {
                const actionsDiv = card.querySelector('.card-actions');
                
                if (race.status === "created") {
                    actionsDiv.innerHTML = `
                        <button class="card-action-btn start-btn" onclick="startRaceFunc('${race.id}')"><i class="fas fa-play"></i> START</button>
                        <button class="card-action-btn invite-btn" onclick="openInviteModalFunc('${race.id}')"><i class="fas fa-envelope"></i> INVITE</button>
                    `;
                    
                    // Add kick list if players joined
                    if (race.players.length > 1) {
                         const kickListDiv = document.createElement("div");
                         kickListDiv.classList.add("kick-list");
                         kickListDiv.innerHTML = '<h4>Join List / Kick:</h4>';
                         
                         race.players.forEach(pSrc => {
                             if (pSrc != localPlayerId) {
                                  let playerName = "Unknown";
                                  raceInfo.allPlayers.forEach(player => { if (player.source == pSrc) playerName = player.playerName; });
                                  
                                  const kickRow = document.createElement("div");
                                  kickRow.classList.add("kick-row");
                                  kickRow.innerHTML = `
                                      <span>${playerName}</span>
                                      <button class="card-action-btn kick-btn" onclick="kickPlayerFunc('${race.id}', '${pSrc}')"><i class="fas fa-ban"></i> Kick</button>
                                  `;
                                  kickListDiv.appendChild(kickRow);
                             }
                         });
                         card.appendChild(kickListDiv);
                    }
                } else if (race.status === "started") {
                    actionsDiv.innerHTML = `<span class="status-msg">RACE STARTED</span>`;
                }
            } else {
                 if (race.status === "started") {
                      card.querySelector('.card-actions').innerHTML = `<span class="status-msg">RACE STARTED</span>`;
                 }
            }

            lobbyGrid.appendChild(card);
        });
        
        raceCountSpan.textContent = count;
        noRacesMsg.style.display = (count === 0) ? "block" : "none";
        });
    }

    // Modal Helper functions (Global scoped)
    window.startRaceFunc = function(raceId) {
        fetch(`https://${GetParentResourceName()}/startRace`, { method: 'POST', body: JSON.stringify({ raceId: raceId }) });
    };

    window.openInviteModalFunc = function(raceId) {
        currentLobbyIdForInvite = raceId;
        invitePlayerModal.style.display = "flex";
    };

    closeInviteModal.onclick = function() {
        invitePlayerModal.style.display = "none";
    };

    confirmInviteBtn.onclick = function() {
        if (inviteIdInput.value) {
            fetch(`https://${GetParentResourceName()}/invitePlayer`, {
                method: 'POST',
                body: JSON.stringify({ raceId: currentLobbyIdForInvite, playerId: inviteIdInput.value })
            });
            invitePlayerModal.style.display = "none";
            inviteIdInput.value = "";
        }
    };

    window.kickPlayerFunc = function(raceId, playerId) {
        fetch(`https://${GetParentResourceName()}/kickPlayer`, {
            method: 'POST',
            body: JSON.stringify({ raceId: raceId, playerId: playerId })
        });
    };

    // Scoreboard Updates
    function updateRaceScoreboard(data) {
        const sbContainer = document.getElementById("scoreboard-container");
        const top5Grid = document.getElementById("sb-top5-grid");
        const currentPlayerGrid = document.getElementById("sb-current-player");

        sbContainer.style.display = "block";
        top5Grid.innerHTML = '';
        currentPlayerGrid.innerHTML = '';

        // 1. Render Top 5
        data.top5.forEach(player => {
            top5Grid.innerHTML += `
                <div class="sb-row">
                    <span class="pos">${player.position}</span>
                    <span class="name">${player.playerName}</span>
                    <span class="laps">${player.lapsCompleted} Laps</span>
                </div>
            `;
        });

        // 2. Render THE PLAYER (Highlighted/Opposite Color)
        const p = data.currentPlayer;
        currentPlayerGrid.innerHTML = `
            <div class="sb-row highlight-row">
                <span class="pos">${p.position}</span>
                <span class="name">${p.playerName} (YOU)</span>
                <span class="laps">${p.lapsCompleted} Laps</span>
            </div>
        `;
    }

    const updateConfig = () => {
        fetch(`https://${GetParentResourceName()}/getConfig`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json; charset=UTF-8',
            },
            body: JSON.stringify({})
        }).then(resp => resp.json()).then(resp => {
            if (resp && resp.Config) {
                const maxPlayersInput = document.getElementById("max-players-input");
                maxPlayersInput.value = resp.Config.MaxLobbyPlayers;
                maxPlayersInput.max = resp.Config.MaxLobbyPlayers;
            }
        }).catch(err => console.log("Config not loaded yet, retrying..."));
    };

    updateConfig();
});