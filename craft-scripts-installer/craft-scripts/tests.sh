#!/bin/bash
# Source color definitions
source ./scripts/theme.sh

# tests.sh
# Script to present a menu for running different test options
clear
DIR="$(dirname "${BASH_SOURCE[0]}")"
PROJECT_ROOT="$(cd "$DIR/.." && pwd)"

show_tests_menu() {
    echo
    echo -e "${BLUE}Which test option would you like to run?${NC}"

    echo -e "\n${YELLOW}Run Visual Tests:${NC}"
    echo -e "${NC}---------------------------------${NC}"
    echo -e "${YELLOW}1.${NC} Resonant Capital"
    echo -e "${YELLOW}2.${NC} Quandt Berndt & Company"

    echo -e "\n${YELLOW}Generate Reference:${NC}"
    echo -e "${NC}---------------------------------${NC}"
    echo -e "${YELLOW}3.${NC} Live Resonant Capital"
    echo -e "${YELLOW}4.${NC} Live Quandt Berndt & Company"

    echo -e "\n${YELLOW}Other:${NC}"
    echo -e "${NC}---------------------------------${NC}"
    echo -e "${YELLOW}0.${NC} Exit"

    echo -e "\n${GREEN}Enter your choice (0-4):${NC}"
    read test_choice

    case $test_choice in
        1)
            echo -e "${YELLOW}Running Visual Tests for Resonant Capital...${NC}"
            cd "$PROJECT_ROOT" && npm run visual:test
            ;;
        2)
            echo -e "${YELLOW}Running Visual Tests for Quandt Berndt & Company...${NC}"
            cd "$PROJECT_ROOT" && npm run visual:test -- --site=qb
            ;;
        3)
            echo -e "${YELLOW}Generating Visual Reference for Resonant Capital...${NC}"
            cd "$PROJECT_ROOT" && npm run visual:ref
            ;;
        4)
            echo -e "${YELLOW}Generating Visual Reference for Quandt Berndt & Company...${NC}"
            cd "$PROJECT_ROOT" && npm run visual:ref -- --site=qb
            ;;
        0)
            echo -e "${YELLOW}Exiting...${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}Invalid option. Please enter a valid number.${NC}"
            ;;
    esac
}

# Make the script executable
chmod +x "$0"

show_tests_menu
