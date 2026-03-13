pragma solidity ^0.8.19;

contract Lottery {

    
    address public owner;
    uint256 public ticketPrice;
    uint256 public lotteryId;
    bool    public isOpen;

    address[] public players;

    struct LotteryRound {
        uint256 id;
        address winner;
        uint256 prize;
        uint256 timestamp;
        uint256 playerCount;
    }

    LotteryRound[] public history;

   

    event LotteryOpened(uint256 indexed lotteryId, uint256 ticketPrice);
    event PlayerEntered(address indexed player, uint256 lotteryId);
    event WinnerPicked(address indexed winner, uint256 prize, uint256 lotteryId);
    event LotteryClosed(uint256 lotteryId);
    event TicketPriceChanged(uint256 newPrice);

   

    modifier onlyOwner() {
        require(msg.sender == owner, "Lottery: caller is not the owner");
        _;
    }

    modifier lotteryOpen() {
        require(isOpen, "Lottery: no active lottery round");
        _;
    }

    modifier lotteryClosed() {
        require(!isOpen, "Lottery: lottery is currently open");
        _;
    }

  
    constructor(uint256 _ticketPrice) {
        require(_ticketPrice > 0, "Lottery: ticket price must be > 0");
        owner       = msg.sender;
        ticketPrice = _ticketPrice;
        lotteryId   = 1;
    }

   
    function openLottery() external onlyOwner lotteryClosed {
        isOpen = true;
        emit LotteryOpened(lotteryId, ticketPrice);
    }

    function pickWinner() external onlyOwner lotteryOpen {
        require(players.length >= 2, "Lottery: need at least 2 players");

        uint256 index  = _pseudoRandom() % players.length;
        address winner = players[index];
        uint256 prize  = address(this).balance;

        
        history.push(LotteryRound({
            id:          lotteryId,
            winner:      winner,
            prize:       prize,
            timestamp:   block.timestamp,
            playerCount: players.length
        }));

        
        delete players;
        isOpen    = false;
        lotteryId += 1;

        
        (bool sent, ) = winner.call{value: prize}("");
        require(sent, "Lottery: failed to send prize");

        emit WinnerPicked(winner, prize, lotteryId - 1);
        emit LotteryClosed(lotteryId - 1);
    }

    function cancelLottery() external onlyOwner lotteryOpen {
        isOpen = false;
        _refundAll();
        delete players;
        emit LotteryClosed(lotteryId);
        lotteryId += 1;
    }


    function setTicketPrice(uint256 _newPrice) external onlyOwner lotteryClosed {
        require(_newPrice > 0, "Lottery: price must be > 0");
        ticketPrice = _newPrice;
        emit TicketPriceChanged(_newPrice);
    }

    function transferOwnership(address _newOwner) external onlyOwner {
        require(_newOwner != address(0), "Lottery: zero address");
        owner = _newOwner;
    }

    function enter() external payable lotteryOpen {
        require(msg.value == ticketPrice, "Lottery: incorrect ticket price");
        players.push(msg.sender);
        emit PlayerEntered(msg.sender, lotteryId);
    }

    function enterMultiple(uint256 _count) external payable lotteryOpen {
        require(_count > 0 && _count <= 20,  "Lottery: 1-20 tickets at a time");
        require(msg.value == ticketPrice * _count, "Lottery: incorrect ETH amount");
        for (uint256 i = 0; i < _count; i++) {
            players.push(msg.sender);
        }
        emit PlayerEntered(msg.sender, lotteryId);
    }

    function getPrizePool() external view returns (uint256) {
        return address(this).balance;
    }

    function getPlayers() external view returns (address[] memory) {
        return players;
    }

    function getPlayerCount() external view returns (uint256) {
        return players.length;
    }

    function getHistoryCount() external view returns (uint256) {
        return history.length;
    }

    function hasEntered(address _addr) external view returns (bool) {
        for (uint256 i = 0; i < players.length; i++) {
            if (players[i] == _addr) return true;
        }
        return false;
    }

    function ticketsOf(address _addr) external view returns (uint256 count) {
        for (uint256 i = 0; i < players.length; i++) {
            if (players[i] == _addr) count++;
        }
    }

    function _pseudoRandom() internal view returns (uint256) {
        return uint256(
            keccak256(
                abi.encodePacked(
                    block.prevrandao,   
                    block.timestamp,
                    players.length,
                    msg.sender
                )
            )
        );
    }

    function _refundAll() internal {
        for (uint256 i = 0; i < players.length; i++) {
            (bool sent, ) = players[i].call{value: ticketPrice}("");
            require(sent, "Lottery: refund failed");
        }
    }

    receive() external payable {
        revert("Lottery: use enter() to participate");
    }
}