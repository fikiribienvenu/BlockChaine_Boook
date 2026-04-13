// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title LabEquipmentBooking
 * @notice Decentralized ICT Lab Equipment Booking System (Multi-Admin Version)
 */
contract LabEquipmentBooking {

    // ─────────────────────────────────────────────
    //  TYPES & STATE
    // ─────────────────────────────────────────────

    enum BookingStatus { Pending, Approved, Rejected, Returned }

    struct Equipment {
        uint256 id;
        string  name;
        bool    isAvailable;
        bool    exists;
    }

    struct Booking {
        uint256       bookingId;
        address       student;
        uint256       equipmentId;
        BookingStatus status;
        uint256       timestamp;
    }

    // ✅ MULTI-ADMIN
    mapping(address => bool) public admins;

    // equipmentId → Equipment
    mapping(uint256 => Equipment) public equipment;
    uint256[] public equipmentIds;

    // bookingId → Booking
    mapping(uint256 => Booking) public bookings;
    uint256 public bookingCount;

    // ─────────────────────────────────────────────
    //  EVENTS
    // ─────────────────────────────────────────────

    event EquipmentRegistered(uint256 indexed equipmentId, string name);
    event BookingRequested(uint256 indexed bookingId, address indexed student, uint256 indexed equipmentId);
    event BookingApproved(uint256 indexed bookingId, address indexed student, uint256 indexed equipmentId);
    event BookingRejected(uint256 indexed bookingId, address indexed student, uint256 indexed equipmentId);
    event EquipmentReturned(uint256 indexed bookingId, address indexed student, uint256 indexed equipmentId);

    // ✅ NEW EVENTS (admin management)
    event AdminAdded(address indexed admin);
    event AdminRemoved(address indexed admin);

    // ─────────────────────────────────────────────
    //  MODIFIERS
    // ─────────────────────────────────────────────

    modifier onlyAdmin() {
        require(admins[msg.sender], "Access denied: admin only");
        _;
    }

    modifier equipmentExists(uint256 _equipmentId) {
        require(equipment[_equipmentId].exists, "Equipment does not exist");
        _;
    }

    modifier bookingExists(uint256 _bookingId) {
        require(_bookingId > 0 && _bookingId <= bookingCount, "Booking does not exist");
        _;
    }

    // ─────────────────────────────────────────────
    //  CONSTRUCTOR
    // ─────────────────────────────────────────────

    constructor() {
        admins[msg.sender] = true; // deployer is first admin
        emit AdminAdded(msg.sender);
    }

    // ─────────────────────────────────────────────
    //  ADMIN MANAGEMENT
    // ─────────────────────────────────────────────

    function addAdmin(address _admin) external onlyAdmin {
        require(_admin != address(0), "Invalid address");
        require(!admins[_admin], "Already admin");

        admins[_admin] = true;
        emit AdminAdded(_admin);
    }

    function removeAdmin(address _admin) external onlyAdmin {
        require(admins[_admin], "Not an admin");
        require(_admin != msg.sender, "Cannot remove yourself");

        admins[_admin] = false;
        emit AdminRemoved(_admin);
    }

    // ─────────────────────────────────────────────
    //  ADMIN FUNCTIONS
    // ─────────────────────────────────────────────

    function registerEquipment(uint256 _id, string calldata _name) external onlyAdmin {
        require(!equipment[_id].exists, "Equipment ID already registered");
        require(bytes(_name).length > 0, "Name cannot be empty");

        equipment[_id] = Equipment({
            id:          _id,
            name:        _name,
            isAvailable: true,
            exists:      true
        });

        equipmentIds.push(_id);

        emit EquipmentRegistered(_id, _name);
    }

    function approveBooking(uint256 _bookingId)
        external
        onlyAdmin
        bookingExists(_bookingId)
    {
        Booking storage b = bookings[_bookingId];
        require(b.status == BookingStatus.Pending, "Booking is not pending");

        b.status = BookingStatus.Approved;
        equipment[b.equipmentId].isAvailable = false;

        emit BookingApproved(_bookingId, b.student, b.equipmentId);
    }

    function rejectBooking(uint256 _bookingId)
        external
        onlyAdmin
        bookingExists(_bookingId)
    {
        Booking storage b = bookings[_bookingId];
        require(b.status == BookingStatus.Pending, "Booking is not pending");

        b.status = BookingStatus.Rejected;

        emit BookingRejected(_bookingId, b.student, b.equipmentId);
    }

    // ─────────────────────────────────────────────
    //  STUDENT FUNCTIONS
    // ─────────────────────────────────────────────

    function requestBooking(uint256 _equipmentId)
        external
        equipmentExists(_equipmentId)
        returns (uint256 bookingId)
    {
        require(equipment[_equipmentId].isAvailable, "Equipment is not available");

        bookingCount++;
        bookingId = bookingCount;

        bookings[bookingId] = Booking({
            bookingId:   bookingId,
            student:     msg.sender,
            equipmentId: _equipmentId,
            status:      BookingStatus.Pending,
            timestamp:   block.timestamp
        });

        emit BookingRequested(bookingId, msg.sender, _equipmentId);
    }

    function returnEquipment(uint256 _bookingId)
        external
        bookingExists(_bookingId)
    {
        Booking storage b = bookings[_bookingId];

        require(b.student == msg.sender, "Only the borrowing student can return");
        require(b.status == BookingStatus.Approved, "Booking must be approved");

        b.status = BookingStatus.Returned;
        equipment[b.equipmentId].isAvailable = true;

        emit EquipmentReturned(_bookingId, msg.sender, b.equipmentId);
    }

    // ─────────────────────────────────────────────
    //  VIEW FUNCTIONS
    // ─────────────────────────────────────────────

    function getAllEquipmentIds() external view returns (uint256[] memory) {
        return equipmentIds;
    }

    function getBooking(uint256 _bookingId)
        external
        view
        bookingExists(_bookingId)
        returns (
            uint256 bookingId,
            address student,
            uint256 equipmentId,
            BookingStatus status,
            uint256 timestamp
        )
    {
        Booking storage b = bookings[_bookingId];
        return (b.bookingId, b.student, b.equipmentId, b.status, b.timestamp);
    }

    function getBookingsByStudent(address _student)
        external
        view
        returns (uint256[] memory)
    {
        uint256 count = 0;

        for (uint256 i = 1; i <= bookingCount; i++) {
            if (bookings[i].student == _student) count++;
        }

        uint256[] memory result = new uint256[](count);
        uint256 idx = 0;

        for (uint256 i = 1; i <= bookingCount; i++) {
            if (bookings[i].student == _student) {
                result[idx++] = i;
            }
        }

        return result;
    }
}